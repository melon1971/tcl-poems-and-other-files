# SPDX-License-Identifier: GPL-3.0-or-later
#
# This program is free software: you can redistribute it and/or modify it
# under the terms of the GNU General Public License as published by the Free
# Software Foundation, either version 3 of the License, or (at your option)
# any later version. It is distributed WITHOUT ANY WARRANTY; without even
# the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR
# PURPOSE. See <https://www.gnu.org/licenses/gpl-3.0.html>.

# unban.tcl - a ban that somebody lifts stays lifted
#
# A ban that a script sets with newchanban is also kept in the bot's own ban
# list, and Eggdrop sets whatever is in that list again the moment it is
# lifted on the channel. Here the ban is taken out of the list instead when
# anyone else lifts it: an op, ChanServ or another bot.
#
# Bots that share their lists each have a copy of the ban, so each of them has
# to load this file, or the one without it sets the ban again.
#
# Left alone: sticky bans (.stick) and global ones (.+ban without a channel).
# Those come off with .-ban.
#
# The scripts that set bans load this file by themselves; a "source" line is
# only needed on a sharing bot that has none of them.

namespace eval ::unban {
	# lifted(<channel>,<mask>) = when, only kept for a minute
	variable lifted
	if {![info exists lifted]} {array set lifted {}}
}

proc ::unban::on_unban {nick uhost hand chan mode mask} {
	# The bot's own -b, or a server putting the modes right after a split:
	# nobody decided anything.
	if {$nick eq "" || [isbotnick $nick]} return
	foreach ban [banlist $chan] {
		set stored [lindex $ban 0]
		if {![string equal -nocase $stored $mask] || [isbansticky $stored $chan]} continue
		killchanban $chan $stored
		variable lifted
		foreach {k when} [array get lifted] {if {[unixtime] - $when > 60} {unset lifted($k)}}
		set lifted([string tolower $chan,$stored]) [unixtime]
		putlog "unban: $nick lifted $stored on $chan, it is not set again"
	}
}

# Eggdrop sends the +b twice when the person is on the channel, the second one
# some seconds later. Lifted in between, the ban would come back after all.
proc ::unban::on_ban {nick uhost hand chan mode mask} {
	variable lifted
	set key [string tolower $chan,$mask]
	if {![isbotnick $nick] || ![info exists lifted($key)] || [unixtime] - $lifted($key) > 60} return
	# in the list again: somebody or some script really set it again
	if {[isban $mask $chan]} return
	pushmode $chan -b $mask
}

bind mode - "* -b" ::unban::on_unban
bind mode - "* +b" ::unban::on_ban

# Several scripts source this file; one line in the log is enough.
if {![info exists ::unban::said]} {
	set ::unban::said 1
	after 0 {unset -nocomplain ::unban::said}
	putlog "unban.tcl is loaded"
}
