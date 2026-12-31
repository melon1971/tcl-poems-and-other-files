# datadir.tcl - one folder for every script's saved data and settings
#
# Each script that keeps a file asks for its own folder:
#     set file [file join [::datadir::dir golf scripts/golf.data*] golf.data]
# That returns <eggdrop>/data/golf, made if missing (only the bot's user can
# read it). The other arguments are old places of the script's files, relative
# to the eggdrop folder (glob patterns allowed). A file found there is moved
# into the folder, unless the folder already has a file of that name: then the
# old one is left alone and logged. Symlinks and other non-plain files are
# never moved.
#
# The scripts load this file by themselves; no "source" line is needed.

namespace eval ::datadir {
	variable serial
	if {![info exists serial]} {set serial 0}
	# files that are there but could not be read; see commit
	variable unread
	if {![array exists unread]} {array set unread {}}
	variable home [file dirname [file dirname [file normalize [info script]]]]
	variable base [file join $home data]
}

proc ::datadir::dir {sub args} {
	variable home
	variable base
	if {![regexp {^[a-zA-Z0-9_-]+$} $sub]} {error "invalid data directory"}
	set d [file join $base $sub]
	ensure_dir $base
	ensure_dir $d
	sweep $d
	foreach pat $args {
		if {![regexp {^[a-zA-Z0-9_.*/-]+$} $pat] || [file pathtype $pat] ne "relative" ||
		    ".." in [file split $pat]} {error "invalid migration path"}
		set parent $home
		foreach part [lrange [file split $pat] 0 end-1] {
			set parent [file join $parent $part]
			if {[catch {file type $parent} kind] || $kind ne "directory"} {set parent "";break}
		}
		if {$parent eq ""} continue
		foreach old [glob -nocomplain -directory $parent -- [file tail $pat]] {
			if {[catch {file lstat $old st}] || $st(type) ne "file"} {continue}
			set new [file join $d [file tail $old]]
			if {![catch {file type $new}]} {
				putlog "datadir: $new is already there, left the old $old alone"
				continue
			}
			if {[catch {file rename -- $old $new} err]} {
				putlog "datadir: cannot move $old to $d: $err"
			} else {
				putlog "datadir: moved $old to $d"
			}
		}
	}
	return $d
}

# A half-written file stays behind when the bot is killed or the PC goes off
# during a save. Remove such files once they are an hour old.
proc ::datadir::sweep {d} {
	foreach f [concat [glob -nocomplain -directory $d -types {f hidden} -- .*.new] [glob -nocomplain -directory $d -types f -- *.new.*]] {
		if {![regexp {^(?:\..+\.\d+\.-?\d+\.\d+\.new|.+\.new\.\d+\.-?\d+)$} [file tail $f]]} continue
		if {[catch {
			file lstat $f st
			if {$st(type) eq "file" && [clock seconds] - $st(mtime) > 3600} {
				file delete -- $f
				putlog "datadir: removed the unfinished file $f"
			}
		} err]} {putlog "datadir: cannot remove $f: $err"}
	}
}

# Keep a copy of a state file that could not be read, before a script that
# starts with empty data writes over it.
proc ::datadir::keep_damaged {path} {
	if {[catch {
		if {[file type $path] ne "file"} {error "not a regular file"}
		# not even readable: then the file itself is put aside
		if {[catch {file copy -force -- $path $path.damaged}]} {file rename -force -- $path $path.damaged}
		unset -nocomplain ::datadir::unread([file normalize $path])
	} err]} {return "no copy could be kept: $err"}
	return "a copy is kept as $path.damaged"
}

proc ::datadir::ensure_dir {path} {
    if {[catch {file type $path} kind]} {
        file mkdir $path
        set kind [file type $path]
        if {$kind eq "directory"} {file attributes $path -permissions 0700}
    }
    if {$kind ne "directory"} {error "expected a data directory"}
}

proc ::datadir::reader {path {limit 33554432}} {
    variable unread
    set kind [file type $path]
    set full [file normalize $path]
    # Until the file is open: remember it, so that the next save keeps it.
    set unread($full) 1
    if {$kind ne "file" || [file size $path] > $limit} {
        error "state file is oversized or not a regular file"
    }
    set fd [open $full {RDONLY NONBLOCK}]
    unset -nocomplain unread($full)
    try {
        fconfigure $fd -blocking 1
        return $fd
    } on error {msg options} {
        catch {close $fd}
        return -options $options $msg
    }
}

# Return an exclusively created, private sibling for atomic replacement.
# Set the caller's path only after open succeeds, so failure cleanup cannot
# unlink an unrelated file.
proc ::datadir::temp {dest var} {
    variable serial
    upvar 1 $var path
    set path ""
    if {![catch {file type $dest} kind] && $kind ne "file"} {error "invalid state destination"}
    set candidate [file join [file dirname $dest] ".[file tail $dest].[pid].[clock clicks].[incr serial].new"]
    set fd [open $candidate {WRONLY CREAT EXCL} 0600]
    set path $candidate
    return $fd
}

proc ::datadir::commit {path dest} {
    variable unread
    if {![catch {file type $dest} kind] && $kind ne "file"} {error "invalid state destination"}
    # The script could not read its old file and is about to save what it has
    # now, often nothing. Put the old file aside first; when even that fails,
    # do not write over it.
    set full [file normalize $dest]
    if {[info exists unread($full)]} {
        if {![catch {file type $dest}]} {
            set old $full.damaged
            for {set n 2} {$n < 10 && ![catch {file type $old}]} {incr n} {set old $full.damaged$n}
            file rename -force -- $dest $old
            putlog "datadir: $dest could not be read before, so it is kept as [file tail $old] and a new one is written"
        }
        unset -nocomplain unread($full)
    }
    file rename -force -- $path $dest
}

# Check the full set of fields before restoring any game variables.
proc ::datadir::check_snapshot {data values arrays} {
    if {[dict get $data version] ne "1" || ![string is wideinteger -strict [dict get $data saved_at]]} {
        error "invalid game version or timestamp"
    }
    foreach section {v a} expected [list $values $arrays] {
        set fields [dict get $data $section]
        if {[lsort [dict keys $fields]] ne [lsort $expected]} {error "unexpected game fields"}
    }
    dict for {key items} [dict get $data a] {
        if {[llength $items] % 2 || [llength $items] > 20000} {error "invalid game array"}
    }
}

# Many scripts source this file; one line in the log is enough.
if {![info exists ::datadir::said]} {
	set ::datadir::said 1
	after 0 {unset -nocomplain ::datadir::said}
	putlog "datadir.tcl is loaded"
}
