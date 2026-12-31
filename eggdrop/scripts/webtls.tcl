# webtls.tcl - web requests over https that can't stop the bot
#
# Tcl's http package makes the encrypted connection in one go: a server that
# accepts the connection and then says nothing stops the whole bot until that
# server hangs up, and -timeout does not help. Simply switching the connection
# to non-blocking keeps the bot alive, but at 100 % CPU for as long as the
# server is silent (tcl-tls 1.8).
#
# So this file makes the connection first, looking every 50 ms how far it is,
# and hands it to the http package when it is ready. For a script it is the
# same as before, only with two other names:
#     ::webtls::register scheme port command     like ::http::register
#     ::webtls::geturl url -command ...          like ::http::geturl
# Differences: -command is required, nothing is returned, and the callback also
# gets the failures while connecting: ::http::status is then "timeout" or
# "error". -timeout covers the connection and the answer together. With
# "-started command", that command gets the token once the request is sent.
#
# The scripts load this file by themselves; no "source" line is needed.

namespace eval ::webtls {
	# commands(scheme): opens the connection, such as {::tls::socket -require 1}
	# waiting(n): a dict for each connection that is not ready yet
	foreach v {commands waiting lookups} {
		variable $v
		if {![array exists $v]} {array set $v {}}
	}
	# ready: {socket host port} of connections the http package may take now
	variable ready
	if {![info exists ready]} {set ready {}}
	variable serial
	if {![info exists serial]} {set serial 0}
}

proc ::webtls::register {scheme port command} {
	variable commands
	package require http
	package require tls
	::http::register $scheme $port ::webtls::take
	set commands($scheme) [list $port $command]
	return
}

proc ::webtls::geturl {url args} {
	variable commands
	variable waiting
	variable serial
	if {![dict exists $args -command]} {error "-command is required"}
	set started ""
	if {[dict exists $args -started]} {
		set started [dict get $args -started]
		dict unset args -started
	}
	# not one of ours, for example plain http
	if {![regexp {^([a-z0-9]+)://} $url -> scheme] || ![info exists commands($scheme)]} {
		set tok [::http::geturl $url {*}$args]
		if {$started ne ""} {{*}$started $tok}
		return
	}
	if {![regexp {^[a-z0-9]+://([A-Za-z0-9._-]+)(?::(\d{1,5}))?(?:[/?#]|$)} $url -> host port]} {error "invalid address"}
	lassign $commands($scheme) usual command
	if {$port eq ""} {set port $usual}
	set limit [expr {[dict exists $args -timeout] ? [dict get $args -timeout] : 0}]
	if {$limit <= 0} {set limit 60000}
	set n [incr serial]
	set waiting($n) [dict create sock "" host $host port $port url $url args $args command $command \
		started $started until [expr {[clock milliseconds] + $limit}]]
	lookup $host $limit [list ::webtls::connect $n]
	return
}

# Look up a name without stopping the bot; callback gets 1 or 0. A socket
# command given a name waits for the name server and the whole bot with it.
# After this the answer is at hand and the socket has it at once.
proc ::webtls::lookup {host limit callback} {
	variable lookups
	variable serial
	set n [incr serial]
	set lookups($n) [list $callback [after $limit [list ::webtls::looked $n 0]]]
	if {[regexp {^[0-9.]+$|:} $host] || ![llength [info commands ::dnslookup]]} {
		after 0 [list ::webtls::looked $n 1]
	} elseif {[catch {dnslookup $host ::webtls::answer $n} err]} {
		putlog "webtls: $host: $err"
		after 0 [list ::webtls::looked $n 0]
	}
	return
}

# Never call back from here: dnslookup can answer before it returns.
proc ::webtls::answer {ip host status n} {after 0 [list ::webtls::looked $n $status]}

proc ::webtls::looked {n ok} {
	variable lookups
	if {![info exists lookups($n)]} return
	lassign $lookups($n) callback timer
	unset lookups($n)
	after cancel $timer
	{*}$callback $ok
}

proc ::webtls::connect {n ok} {
	variable waiting
	if {![info exists waiting($n)]} return
	set w $waiting($n)
	if {[clock milliseconds] >= [dict get $w until]} {return [failed $n timeout "no answer"]}
	if {!$ok} {return [failed $n error "the name [dict get $w host] was not found"]}
	if {[catch {
		set sock [{*}[dict get $w command] -async [dict get $w host] [dict get $w port]]
		dict set waiting($n) sock $sock
		fconfigure $sock -blocking 0
	} err]} {return [failed $n error $err]}
	after 50 [list ::webtls::step $n]
}

# Look how far a connection is
proc ::webtls::step {n} {
	variable waiting
	if {![info exists waiting($n)]} return
	set sock [dict get $waiting($n) sock]
	if {[clock milliseconds] >= [dict get $waiting($n) until]} {return [failed $n timeout "no answer"]}
	if {[catch {fconfigure $sock -error} err] || $err ne ""} {return [failed $n error $err]}
	if {[catch {::tls::handshake $sock} done]} {
		if {![string match *unavailable* $done] && [lindex $::errorCode 1] ne "EAGAIN"} {return [failed $n error $done]}
		set done 0
	}
	if {$done} {
		start $n
	} else {
		after 50 [list ::webtls::step $n]
	}
}

# The connection is ready and its certificate is checked: send the request
proc ::webtls::start {n} {
	variable waiting
	variable ready
	set w $waiting($n)
	set sock [dict get $w sock]
	set args [dict get $w args]
	dict set args -timeout [expr {max(500, [dict get $w until] - [clock milliseconds])}]
	set mine [list $sock [dict get $w host] [dict get $w port]]
	lappend ready $mine
	set bad [catch {::http::geturl [dict get $w url] {*}$args} tok]
	if {$bad} {
		drop $mine
		return [failed $n error $tok]
	}
	# a newer http package may take it a moment later
	if {$mine in $ready} {after 5000 [list ::webtls::drop $mine]}
	unset waiting($n)
	if {[dict get $w started] ne ""} {{*}[dict get $w started] $tok}
}

# Close a connection that was not taken, nobody else would
proc ::webtls::drop {mine} {
	variable ready
	set i [lsearch -exact $ready $mine]
	if {$i < 0} return
	set ready [lreplace $ready $i $i]
	catch {close [lindex $mine 0]}
}

# The http package asks for its connection here
proc ::webtls::take {args} {
	variable ready
	lassign [lrange $args end-1 end] host port
	set i 0
	foreach r $ready {
		if {[string equal -nocase [lindex $r 1] $host] && [lindex $r 2] == $port} {
			set ready [lreplace $ready $i $i]
			return [lindex $r 0]
		}
		incr i
	}
	error "no connection to $host is ready, use ::webtls::geturl"
}

# Tell the script. Its callback expects a token of the http package, so make one
# that says what went wrong; ::http::cleanup removes it like any other.
proc ::webtls::failed {n status err} {
	variable waiting
	set w $waiting($n)
	unset waiting($n)
	catch {close [dict get $w sock]}
	set tok ::webtls::failed$n
	array set $tok [list status $status error $err http "" body "" meta {} type "" coding "" \
		url [dict get $w url] totalsize 0 currentsize 0]
	{*}[dict get $w args -command] $tok
}

# Many scripts source this file; one line in the log is enough.
if {![info exists ::webtls::said]} {
	set ::webtls::said 1
	after 0 {unset -nocomplain ::webtls::said}
	putlog "webtls.tcl is loaded"
}
