##############################################################################
# channel.tcl -- make the bot join or leave a channel from any channel it is in
#
#   !joinchan #channel   the bot joins #channel and stays there, also after a
#                        restart
#   !partchan #channel   the bot leaves #channel and forgets it, like .-chan:
#                        the channel's settings, bans and user flags are
#                        erased for good
#   !chanhelp            these commands
#
# Bot owners only (global +n), the same as .+chan and .-chan on the
# partyline. Anyone else gets no answer. Answers are sent as a NOTICE.
#
# Every bot that loads this script obeys. With two such bots in one channel,
# "!joinchan #channel" sends both of them.
#
# INSTALL: add this next to the other load_script lines in the bot's .conf,
# then .rehash:
#   load_script scripts/channel.tcl
##############################################################################

namespace eval ::channelcmd {}

proc ::channelcmd::say {nick text} { putserv "NOTICE $nick :$text" }

# Eggdrop knows a channel speaker only by hostmask. A stored mask that ends in
# a bare wildcard (*!*@*) fits everybody, so it does not prove who this is.
proc ::channelcmd::host_ok {nick uhost hand} {
    foreach mask [getuser $hand HOSTS] {
        if {![matchstr $mask "$nick!$uhost"]} { continue }
        if {![regexp {^[*?.:]*$} [lindex [split $mask @] end]]} { return 1 }
    }
    return 0
}

# joinchan and partchan return the text for the owner.
proc ::channelcmd::joinchan {chan} {
    # channel add and -inactive both send the JOIN themselves.
    if {![validchan $chan]} {
        channel add $chan
    } elseif {[channel get $chan inactive]} {
        channel set $chan -inactive
    } elseif {[botonchan $chan]} {
        return "I am already on $chan"
    } else {
        return "$chan is already on my channel list, but I can't get in (banned, invite-only, keyed or full?) -- I keep retrying"
    }
    savechannels
    return "joining $chan"
}

proc ::channelcmd::partchan {chan} {
    if {![validchan $chan]} { return "I am not on $chan" }
    if {[channel get $chan static]} { return "$chan is set in the config file; remove it there" }
    # Not done right here: this can be the very channel whose line Eggdrop is
    # still processing.
    after 0 [list ::channelcmd::remove $chan]
    return "leaving $chan and removing it, with its settings, bans and user flags"
}

proc ::channelcmd::remove {chan} {
    if {[catch {
        channel remove $chan
        savechannels
    } err]} { putlog "\[channel\] !partchan $chan failed: $err" }
}

proc ::channelcmd::run {cmd nick uhost hand chan text} {
    if {![host_ok $nick $uhost $hand]} {
        putlog "\[channel\] DENIED: $nick ($hand) in $chan tried !$cmd, but matches that handle only through a hostmask that fits everyone. Give $hand a tighter hostmask."
        return 0
    }
    set words [regexp -all -inline {\S+} $text]
    set target [lindex $words 0]
    if {[llength $words] != 1} {
        say $nick "usage: !$cmd <#channel>"
    } elseif {![regexp {^[#&][^,[:cntrl:]]+$} $target] || [string length $target] > 80} {
        # A comma would name several channels; 80 is Eggdrop's longest name.
        say $nick "'[string range $target 0 40]' is not a single valid channel name"
    } else {
        putlog "\[channel\] $nick ($hand) in $chan: !$cmd $target"
        if {[catch {$cmd $target} reply]} { set reply "!$cmd $target failed: $reply" }
        say $nick $reply
    }
    return 1
}

proc ::channelcmd::on_join {nick uhost hand chan text} { run joinchan $nick $uhost $hand $chan $text }
proc ::channelcmd::on_part {nick uhost hand chan text} { run partchan $nick $uhost $hand $chan $text }

proc ::channelcmd::on_help {nick uhost hand chan text} {
    say $nick "\002!joinchan <#channel>\002 -- makes me join a channel and stay in it, also after a restart."
    say $nick "\002!partchan <#channel>\002 -- makes me leave a channel and removes it from my channel list. This erases its settings, bans and user flags for good."
    return 1
}

bind pub n !joinchan ::channelcmd::on_join
bind pub n !partchan ::channelcmd::on_part
bind pub n !chanhelp ::channelcmd::on_help

putlog "channel.tcl is loaded"
