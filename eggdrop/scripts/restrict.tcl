# Copyright (C) 2026 Eggdrop Scripts Project
# SPDX-License-Identifier: GPL-3.0-or-later
#
# This program is free software: you can redistribute it and/or modify it
# under the terms of the GNU General Public License as published by the Free
# Software Foundation, either version 3 of the License, or (at your option)
# any later version. It is distributed WITHOUT ANY WARRANTY; without even
# the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR
# PURPOSE. See <https://www.gnu.org/licenses/gpl-3.0.html>.

##############################################################################
# SETTINGS: how long +R stays on, in whole MINUTES (1 to 1440).
# Two ways to change them; a +R that is already on keeps its time:
#   - by command: !restricttime in the channel or .autorestrict time on the
#     partyline. Works at once and is kept across a .rehash or restart.
#   - here: change a number, save, then .rehash the bot. A number changed
#     here overrules one that was set by command.
##############################################################################
namespace eval ::autorestrict {
    variable trustedop_ban_minutes  45   ;# after a ban set by trustedop (*!*@trusted.example)
    variable other_ban_minutes 15   ;# after a ban set by anyone else
}

##############################################################################
# autorestrict.tcl -- Eggdrop script: channel +R after a ban
#
# Behavior:
#   - A BAN (+b) on a managed channel is the only thing that makes this
#     script set +R (item 39). It waits push_delay_seconds (2) first and
#     looks at the channel again: if someone else (trustedop) has set +R by
#     then, the bot sets none and only times theirs (item 41):
#       - a ban set by trustedop (long_ban_masks, *!*@trusted.example):
#         trustedop_ban_minutes (45)
#       - a ban set by anyone else: other_ban_minutes (15)
#     Kicks do nothing. Bans replayed by a server after a netsplit do
#     nothing either.
#   - A countdown then turns it back off (-R) by itself.
#   - If +R is already on, it is not set twice, and the running countdown
#     is not restarted or cut short. The one exception: a ban with a longer
#     time (trustedop's) lengthens a shorter countdown to its full time from
#     that ban.
#   - EVERY +R on a managed channel is timed for removal, also one set by
#     an op or another script. See item 36 below. ".autorestrict clear
#     <chan>" makes the script forget one that should stay. It will never
#     be set TWICE for the same episode: if a countdown is already running
#     for the channel, a fresh +R notification does not start a second one.
#   - If a human (or another script/bot) removes +R manually before the
#     countdown finishes, the countdown is cancelled and +R is NOT put back
#     on its own. It only comes back the next time +R is set again.
#   - This script never pushes a redundant +R: it checks the channel's
#     live mode first and only sets +R if it is not already on.
#   - Channel users can ask !restricthelp (public, no flags required) to
#     see why the channel is +R, in plain language, with the current
#     numbers filled in. !restricttime shows both times; bot masters can
#     change them with it. Ops keep .autorestrict on the partyline for
#     status/time/off/clear (master flag).
#
# Load with (in your eggdrop.conf):
#   source scripts/restrict.tcl
#
# ---------------------------------------------------------------------------
# Fixed in this pass
# ---------------------------------------------------------------------------
#   The root cause behind most of these: the script kept a private model of
#   the channel's mode and never once reconciled it against reality. It now
#   asks the channel (getchanmode) at every decision point, and tracks
#   whether the +R currently on is one IT set.
#
#   1. RE-SOURCING LEFT STALE STATE AND ORPHANED TIMERS.  "array set a {}"
#      is a merge, not a reset, and no pending timer was ever killed. On a
#      second source, active($chan) survived as 1, so trigger read
#      was_active as true and +R was NEVER SET AGAIN -- exactly the failure
#      the old comment said it was guarding against. The old utimer stayed
#      live and fired -R on the old schedule, and the stale timer id left
#      in timer_id() could later be handed to killutimer after Eggdrop had
#      recycled it, killing ANOTHER script's timer.  Timers are now killed
#      and the timer array is array unset; ownership and deadline are
#      deliberately KEPT across a reload and the countdown is re-armed from
#      the stored deadline (resync_all), so a reload no longer strands a +R
#      this script is responsible for.
#
#   2. +R COULD BE LEFT ON PERMANENTLY.  Three separate paths:
#        (a) expire pushed -R with no botonchan/botisop test and no retry,
#            so being deopped or split at the 45-minute mark silently lost
#            the mode change while the state was cleared anyway;
#        (b) a bot rejoin cancelled the pending -R and forgot the channel,
#            while the +R itself survived the bot's absence;
#        (c) nothing noticed the bot being deopped or leaving.
#      expire now verifies it can act, retries on retry_seconds while it
#      cannot, and keeps the deadline so a rejoin resumes it. on_join
#      reconciles against the real mode instead of wiping state. The
#      retry loop gives up only after max_overdue_secs, with a log line.
#
#   3. IT REMOVED A +R AN OPERATOR SET DELIBERATELY.  getchanmode was never
#      called and +R by another party was never noticed, so "was_active"
#      only ever reflected what this script did. An op's permanent +R,
#      followed by any kick, got a 45-minute countdown attached to it and
#      was then dropped. Ownership is now explicit: a +R this script did
#      not set is recorded as unowned and is never removed or timed.
#
#      NOTE: item 26 below (a later, deliberate behaviour change, not a
#      bug fix) temporarily superseded the "never removed or timed" half
#      of this, making any +R get timed for removal regardless of who set
#      it -- but item 35 (further below) reverted that half again, per a
#      later request: an operator's own +R is once more never removed or
#      timed. The fix in THIS item still stands for what it actually
#      guarded against: the countdown that removes it is not a byproduct
#      of some unrelated kick 45 minutes later, and a currently-running
#      countdown is never restarted just because another +R notification
#      comes in.
#
#   4. CHANNEL MATCHING WAS CASE-SENSITIVE.  lsearch -exact meant a server
#      presenting #Mafia against a configured #mafia silently did nothing
#      at all, and the per-channel arrays keyed on the raw string, so two
#      casings of one channel became two independent countdowns. Matching
#      and all state keys are now casefolded (rfc1459).
#
#   5. NO VERIFICATION THAT EITHER MODE TOOK.  pushmode calls are now
#      wrapped in catch, and ownership is only claimed once the +R is
#      actually queued.
#
#   6. force_restart EXTENDED THE COUNTDOWN WITHOUT RE-CHECKING OPS.  A ban
#      while +R was already on re-armed the timer with no test that the bot
#      could still lift it later. It now re-checks, and warns if it cannot.
#
#   7. ONLY THE FAILURE PATH WAS LOGGED.  Setting +R, extending it, and
#      lifting it are now all logged, with who triggered it and when it is
#      due off, so an op can tell why a channel went registered-only.
#
#   8. ANY SINGLE BAN BOUGHT 45 MINUTES, RENEWABLE WITHOUT LIMIT, including
#      by bans replayed by the server during a netjoin. Extensions are now
#      capped at max_total_secs from the moment +R first went on, and modes
#      coming from a server rather than a user are ignored
#      (ignore_server_modes).
#
#   9. on_kick FIRED WHEN THE BOT ITSELF WAS KICKED and logged once per
#      kick while unopped -- free log volume during a kick flood. Kicks of
#      the bot are ignored and the "cannot act" warning is rate limited per
#      channel (warn_cooldown).
#
#  10. $::botnick read directly instead of isbotnick (missing rfc1459 case
#      equivalence), and "bind mode - *" invoked the proc for every mode
#      change on every channel. Both tightened.
#
#  11. STATE DID NOT SURVIVE A REAL BOT RESTART (.restart / process
#      relaunch), only a re-source. "state" is a plain Tcl array, so a
#      full restart wiped it. The next kick/ban after a restart then saw
#      +R already on with owned=0 (nothing recorded it), treated it as an
#      operator's deliberate +R, and left it on forever with no timer --
#      the exact permanent-+R failure mode item 2/3 fixed for reloads,
#      just reachable via a different path. State is now mirrored to a
#      flat file (state_file) on every st_put/st_clear and reloaded from
#      it on a fresh interpreter (state array not yet existing), so
#      resync_all has something to re-arm from even after a hard restart.
#
#  12. DEAD CODE: an unbind for ::autorestrict::on_mode, a proc that has
#      never existed in this script (leftover from an earlier generic
#      "bind mode - *" design, superseded by the specific +b/+R/-R binds
#      below). It was a harmless no-op catch{}, but confusing; removed.
#
# ---------------------------------------------------------------------------
# Fixed in the pass after that
# ---------------------------------------------------------------------------
#  13. LEAKED utimers ON EVERY REJOIN. on_join armed `utimer 10 resync`
#      with nothing tracking or deduplicating it, so a flapping netsplit
#      queued one resync per rejoin -- and unlike the -R countdown these
#      ids were in no array, so the reload cleanup could not kill them
#      either. They are tracked per channel now, replaced rather than
#      stacked, and the (re)load sweep matches the CORE timer table by
#      command name (the same technique used for expire) instead of
#      trusting an in-namespace id table that a fresh interpreter does
#      not have.
#
#  14. A KICK FLOOD REWROTE THE STATE FILE ONCE PER KICK. st_put/st_clear
#      call st_save unconditionally, and trigger re-recorded "+R is not
#      ours" on every single kick while an operator's +R was up -- so a
#      flood turned into one temp-file-create + rename per kick. Both
#      accessors now no-op when nothing actually changed.
#
#  15. st_load TRUSTED THE STATE FILE COMPLETELY: no type check on the
#      path, an unbounded read, no validation of any field. A file the
#      bot writes is not automatically a file only the bot can write --
#      it sits in the working directory with a predictable name, which
#      is why st_save already defends against a planted symlink. The
#      read side now applies the same defenses as the write side, caps
#      what it reads, validates every field (channel shape, integer
#      ranges, sane deadlines), and drops bad records instead of
#      arming a countdown from them. A garbage deadline previously
#      defeated the max_overdue_secs give-up check outright.
#      st_load also leaked the file channel if [gets] errored mid-read.
#
#  16. NO CONFIG VALIDATION. restrict_seconds 0 (or a typo) armed an
#      instant-expiry loop; a negative retry_seconds or an empty
#      state_file path failed in stranger ways. All knobs are checked
#      at load and forced to their defaults with a log line.
#
#  17. THE LOAD BANNER HARDCODED "45 minutes" and the header docs
#      hardcoded the same, so editing restrict_seconds made the script
#      describe itself incorrectly. Both derive from the variable now.
#
#  18. NO WAY TO SEE WHAT IT WAS DOING. There was no command at all: an
#      op wondering why a channel was +R had only the log. Added
#      .autorestrict (master flag) with status/off/clear subcommands
#      and its own usage text.
#
#  19. BINDS WERE UNBOUND BY LITERAL VALUE, so editing a mask or flag
#      left the old bind live alongside the new one after a rehash.
#      What was actually registered is tracked and unbound instead.
#
#  21. REMOVING A CHANNEL FROM restrict_channels STRANDED ITS +R AND
#      LEAKED ITS RECORD. state survives a rehash by design and is
#      reloaded from disk after a restart, but resync -- the only thing
#      that ever revisits a stored record -- returned immediately for a
#      channel no longer in restrict_channels. So the record was never
#      armed, never cleared, and came back to the same early return on
#      every reload: a channel this script still held an owned +R on kept
#      it, with no countdown and nothing tracking it, and .autorestrict
#      status kept printing "ours, +R, due off in Nm" off a deadline no
#      timer would ever reach. resync now drops the record and logs which
#      case it was, loudly when the +R was ours, matching what the
#      max_overdue_secs give-up path already does.
#
#  22. THREE STRAY NAMESPACE VARIABLES. The (re)load timer sweep runs at
#      namespace-eval level, where `if` and `catch` create no scope, so
#      its loop variables k, v and u persisted as ::autorestrict::
#      namespace variables after every load. The bind block at the bottom
#      already unsets b and err for exactly this reason; these three were
#      missed.
#
#  20. from_server ONLY RECOGNISED an empty or "*" uhost. Eggdrop builds
#      differ in what they pass for a server-sourced mode; a server name
#      in $nick with no user handle is now also treated as one, so the
#      netjoin-replay defense (item 8) doesn't depend on which shape a
#      given build uses.
#
# ---------------------------------------------------------------------------
# Added after that (behaviour change, not a bug fix)
# ---------------------------------------------------------------------------
#  23. TRIGGER SOURCE IS NOW RESTRICTED (trusted_masks). Previously ANY
#      kick and ANY ban by anyone set the channel +R, so a single op
#      clearing out one troublemaker -- or any other bot in the channel
#      doing routine enforcement -- put the whole channel on
#      registered-only for 45 minutes. A kick/ban now only counts if the
#      source matches trusted_masks (default *!*@trusted.example); everyone
#      else's is ignored silently, both for the initial +R and for the
#      ban-extends-the-countdown path.
#
#      This narrows what the script reacts to, so nothing that used to be
#      lifted can start being stranded by it: ownership, the countdown,
#      resync and the give-up path are untouched, and a +R already owned
#      still expires on schedule even if no further trusted event arrives.
#      Note it is a host match, not an Eggdrop user-flag check -- the bot
#      does not need the setter in its userfile.
#
#  24. ADDED !restricthelp, MERGED INTO THIS FILE RATHER THAN SHIPPED AS
#      ITS OWN SCRIPT. .autorestrict was DCC/master-only, so a channel
#      user hit with +R had no way to ask the bot anything about it --
#      only ops on the partyline could. !restricthelp (public, rate
#      limited, config-validated, rehash-safe -- same patterns as
#      masterhelp.tcl and the same bound-list tracking as the five binds
#      above) answers that in-channel: overview/trigger/ban/kick/scope/
#      manual topics, built fresh on every call straight from this
#      script's own restrict_seconds/max_total_secs/restrict_channels/
#      trusted_masks -- not a copy of those numbers, so editing one and
#      rehashing can never leave the help text describing stale behavior.
#      A cooldown sweep for its own rate-limit tables piggybacks on the
#      generic "kill every pending ::autorestrict::* utimer" reload sweep
#      already at the top of this file, so it needed no separate dedup
#      logic of its own.
#
#      If an earlier standalone restricthelp.tcl is still being sourced
#      alongside this one, REMOVE IT (or stop sourcing it) before loading
#      this version -- two scripts both binding "pub - !restricthelp"
#      means the trigger answers twice per use, against two independent
#      rate-limit tables, and only one of the two ever reads this
#      script's live config.
#
#  25. AUDIT PASS OVER THE HELP COMMAND ITSELF. Four defects, three of
#      them carried over from the standalone version:
#
#      (a) THE percmd COOLDOWN TABLE WAS KEYED ON A CONSTANT. cmd_help
#          passed $help_trigger as the "topic", so every call from one
#          user produced an identical key and help_last_percmd became a
#          byte-for-byte duplicate of help_last_global -- twice the
#          memory for zero extra throttling -- while the variable's own
#          comment advertised the key as "id,topic". Under scope
#          "percmd" it also meant the per-topic limit did not exist.
#
#      (b) FIXING (a) NAIVELY WOULD HAVE BEEN WORSE. The topic comes
#          straight from the user, so keying on it raw lets
#          "!restricthelp <4kb of junk>", repeated with fresh junk each
#          time, mint unlimited distinct multi-kilobyte array keys --
#          precisely the attack help_id already caps nick and host
#          against. Unrecognised topics now collapse into one shared
#          bucket, bounding a user's key count by the topic list.
#
#      (c) NO channel_allowed GATE. It was the only bind here without
#          one, so it answered in every channel the bot sits in and told
#          people in unmanaged channels that "this channel" goes +R,
#          naming a managed scope belonging to some other channel.
#
#      (d) THE TARGET OF A REPLY WAS UNSANITIZED while its text was.
#          pub_safe strips control bytes but leaves spaces, which is
#          correct for a message body and wrong for a target: a space
#          there splits "$verb $target :$text" into a different IRC
#          command. Targets now go through pub_target instead.
#
#      Ordering matters in the fix for (c): the rate-limit check runs
#      BEFORE the not-managed-here reply, not after. The obvious
#      arrangement -- bail out early on an unmanaged channel -- would
#      have left that one reply path unthrottled in exactly the channels
#      where anyone could hold down the trigger.
#
#  26. ANY +R NOW STARTS THE REMOVAL COUNTDOWN, NOT JUST ONE THIS SCRIPT
#      SET ITSELF. Items 3/23 above deliberately made this script leave
#      an operator's (or anyone else's) +R alone forever. In practice
#      that meant a manually-set +R -- or one set by another script, or
#      seen already on join -- never came back off on its own, which
#      turned out not to be what was wanted: the request is for +R on a
#      managed channel to ALWAYS be temporary, regardless of who set it,
#      while the TRIGGER (what causes a fresh +R to go on, and what
#      restarts an already-running countdown) stays restricted to
#      trusted_masks exactly as before.
#
#      What changed, concretely:
#        - on_mode_restrict_on (the confirmed +R echo) now claims and
#          times ANY +R it did not itself just push, instead of recording
#          it as "not ours, leave alone". It only skips doing this if a
#          countdown is ALREADY running for that channel -- so a trusted
#          ban's own +R-then-extend sequence, or two +R notifications
#          arriving close together, never starts a second, overlapping
#          countdown.
#        - resync (join / reload reconciliation) does the same: +R found
#          on the channel with nothing tracking it gets claimed and timed
#          from now, rather than being left permanently alone.
#        - trigger()'s "already +R but nothing tracked it yet" edge case
#          (which should now be rare, since the two paths above claim it
#          first) also claims and times it rather than leaving it alone,
#          for the same reason.
#        - Untouched: what causes trigger() to PUSH a fresh +R (a trusted
#          kick or ban), what RESTARTS an already-running countdown (a
#          fresh trusted ban only), the "never push +R if already on"
#          check, the "never push -R unless the live mode is actually on"
#          check in expire, and the max_total_secs cap.
#        - .autorestrict status/help, !restricthelp's text, and the load
#          banner are updated to describe this rather than the old
#          "never removed" behaviour, so nobody reads stale docs.
#
#      NOTE: item 35 (further below) reverts this item's claiming behaviour
#      again, per a later request -- a +R this script did not push itself
#      is back to never being claimed or timed, on all three paths listed
#      above. This item's description is kept as a historical record of
#      what changed and why at the time.
#
#  27. REMOVED THE trigger_delay_seconds DELAY BEFORE PUSHING +R (was
#      inconsistently 0 by default but silently forced to 3 on any
#      invalid value). Per request, a trusted kick/ban now decides
#      whether to push +R immediately, with no artificial wait -- it
#      still checks the channel's LIVE mode first via chan_has_mode and
#      only pushes +R if that check shows it is not already on, so this
#      does not reopen the double-+R problem the delay was never actually
#      needed to prevent (that race was already closed unconditionally by
#      the pending() flag in trigger(), delay or no delay -- see that
#      comment). trigger_delay_seconds is kept as a knob (default 0, and
#      now correctly forced back to 0 rather than 3 on an invalid value)
#      in case a real race against an external actor is ever observed,
#      but it no longer runs by default.
#
#  28. `.autorestrict off` COULD STRAND +R. It cancelled the only -R timer
#      before pushmode, then returned immediately on a pushmode error. That
#      left state owned=1 but no timer, so status still showed a countdown
#      while nothing could ever reach expire(). It also cleared state
#      immediately after a successful queue, even though pushmode returning
#      only means the MODE was queued, not that the server confirmed it.
#      The off path now keeps ownership until -R is actually observed,
#      retries failed queue attempts, and schedules an immediate confirmation
#      check after a successful queue. This preserves the same "never strand
#      a +R" invariant as expire(), including across deop/split/retry paths.
#
#  29. CONFIG/STATE HARDENING. restrict_channels is validated once at load
#      time (bad entries dropped, list bounded); help_trigger is constrained
#      to a safe single IRC token; oversized state files are rejected before
#      reading; and malformed in-memory state left over from a previous
#      source/revision is discarded instead of reaching timer/mode code.
#
# ---------------------------------------------------------------------------
# Added after that (deliberate behaviour change: bans removed, per request)
# ---------------------------------------------------------------------------
#  30. BAN-BASED TRIGGERING REMOVED ENTIRELY. Per request, this script no
#      longer reacts to +b in any way. Removed outright:
#        - on_mode_ban and its "bind mode - * +b" registration.
#        - max_total_secs (the extension-cap knob) and its validation --
#          it existed solely to bound repeated ban-driven extensions, which
#          no longer happen.
#        - ignore_server_modes / from_server -- these existed solely to stop
#          a netjoin replaying old +b's from extending the countdown, which
#          is no longer a code path at all.
#        - trigger_delay_seconds / schedule_trigger -- these existed solely
#          to avoid a race between on_kick and on_mode_ban firing in the
#          same event tick. With only one trigger source left, that race
#          cannot happen, so the delay machinery is gone rather than kept
#          as dead config.
#        - trigger()'s $force_restart parameter and its whole
#          countdown-restart/extend branch. Item 26's "claim an untracked
#          +R" behaviour is UNCHANGED and kept (it is not ban-specific --
#          see the header bullet on it above) but trigger() now does
#          nothing at all, on purpose, when +R is already on AND already
#          timed: no restart, no extension, no re-log, matching the
#          request that an already-set +R is never set (or touched) again.
#
#  31. THE NATIVE "bind kick" EVENT WAS REMOVED AS A TRIGGER, THEN
#      RESTORED (see item 34). This item originally replaced on_kick with
#      a specific TEXT match: a channel message or notice containing the
#      phrase "has been kicked from #chan" (kick_notice_regexp, NOT
#      anchored to the whole line -- see that variable's comment), watched
#      via bind pubm and/or bind notc per kick_notice_watch_pubm/
#      kick_notice_watch_notc. The target channel (the one that gets +R)
#      is parsed OUT OF THE MESSAGE TEXT, not taken from where the message
#      was posted -- this is what lets a central kick-log/relay channel
#      restrict a DIFFERENT channel than the one the report was seen in.
#
#      That text-matching path is still here and still works exactly as
#      described, for anyone who does have such a relay. But nothing about
#      this network actually posts that phrase as a channel message or
#      notice -- "has been kicked from #chan" only ever appears as an IRC
#      CLIENT'S OWN DISPLAY of the native KICK command, which this script
#      never saw at all once this item removed "bind kick". The upshot:
#      with only the text-matching path, this script could never trigger
#      on a real kick on this network -- see item 34, which restores a
#      native trigger alongside this one.
#
#      Trust for a matching TEXT message is anchored to whoever actually
#      SENT that message (checked against trusted_masks) -- NOT to any
#      kicker name that may appear inside the message text, which is just
#      free-form text as far as that path is concerned and must never be
#      trusted on its own: anyone who can talk in a channel/notice the bot
#      hears could type a lookalike line otherwise. If trusted_masks is
#      meant to authorize a specific operator for the text path, it must
#      therefore list the mask of whatever actually POSTS these kick
#      reports (a services pseudo-client, a relay bot, etc.), not
#      necessarily that operator's own hostmask, unless their own client
#      is what sends the report text directly.
#
#  32. ESCALATING DURATION, PER REQUEST. +R no longer always lasts the
#      same length of time. restrict_seconds (default 5m) is the normal
#      duration; if a qualifying kick report arrives within
#      escalate_window_seconds (default 10m) of the last time -R actually
#      fired on that channel, the fresh +R this time lasts
#      escalate_seconds (default 45m) instead. This tracks, per channel,
#      the unixtime of the last CONFIRMED -R (on_mode_restrict_off, which
#      fires for -R however it happened -- this script's own expire(), a
#      manual .autorestrict off, an op typing it by hand, anything) in a
#      new in-memory-only "last_off" array; trigger() consults it only in
#      the "+R is currently off, push a fresh one" branch -- claiming an
#      already-on, untracked +R (item 26) never escalates, since that is
#      not a kick report pushing anything.
#
#      last_off is deliberately NOT mirrored to state_file the way
#      "state" is: losing it across a real restart just means one
#      escalation window resets to normal, which is a far smaller
#      consequence than what state_file's persistence protects against
#      (a stranded +R). state_record_valid/st_load's "deadline can't be
#      absurdly far in the future" sanity bound is now measured against
#      whichever of restrict_seconds/escalate_seconds is larger, since an
#      escalated record's deadline legitimately sits further out than
#      restrict_seconds alone would allow.
#
# ---------------------------------------------------------------------------
# Audit pass (dead code / bugs / vulns / leaks / rehash-restart-array bugs)
# ---------------------------------------------------------------------------
#  33. Two defects found on a full read-through, neither previously flagged:
#        (a) st_load's "refusing state ... file is missing/unreadable or
#            larger than 256KiB" log line was missing its line-continuation
#            backslash, so it printed with a long run of literal spaces
#            baked into the string instead of the intended single space.
#            Cosmetic only -- it never affected which files were accepted
#            or rejected -- but a garbled log line is exactly the kind of
#            thing an op reads while trying to diagnose a real problem, so
#            it is fixed.
#        (b) last_off($c) (item 32) was never removed when resync() drops a
#            channel that has been taken out of restrict_channels -- state,
#            the timer and the resync record are all cleaned up on that
#            path, but last_off was not, so a config edit that shrinks
#            restrict_channels left one stale, never-reclaimed entry behind
#            per removed channel forever. Bounded (restrict_channels is
#            itself capped at 128 entries) and harmless on its own -- it
#            cannot strand a mode or affect any other channel's escalation
#            -- but it is a genuine small leak, so resync() now clears it
#            in the same place it already clears everything else for a
#            channel it no longer manages.
#      Everything else examined -- every array's init-once guard, every
#      bind's unbind-by-record handling, the symlink/size/type defenses on
#      both sides of state_file, the pending()/isbotnick double-+R guards,
#      the retry/give-up paths in expire() and dcc_cmd's off subcommand,
#      and the config validation block -- held up: no further dead code,
#      unbounded growth, or restart/rehash-unsafe state was found.
#
# ---------------------------------------------------------------------------
# Confirmed defect fix (this pass)
# ---------------------------------------------------------------------------
#  34. THE SCRIPT COULD NEVER ACTUALLY TRIGGER ON THIS NETWORK. Confirmed
#      directly: the "has been kicked from #chan" line item 31 relies on
#      is only ever produced by the reporter's own IRC CLIENT as its local
#      display of the native KICK command -- nothing posts that phrase as
#      an actual channel PRIVMSG/NOTICE the bot receives. Since item 31
#      also removed the native "bind kick" trigger, there was, in practice,
#      NO working trigger path at all: a real kick on a managed channel did
#      nothing, ever, regardless of who did the kicking.
#
#      Fix: restored a native "bind kick" trigger (on_native_kick), used
#      ALONGSIDE the existing text-matching path rather than instead of
#      it, so a future relay/log-bot setup (what item 31 was originally
#      for) still works unmodified. For a native kick, trust is anchored
#      to the ACTUAL KICKER's nick!user@host (Eggdrop's own kick bind
#      arguments), checked against trusted_masks exactly like the text
#      path checks a message's sender -- not to any name embedded in a
#      reason string. The bot's own kicks are ignored (isbotnick), the
#      same guard the old pre-item-31 on_kick had (see item 9). Both
#      paths funnel into the same trigger()/escalation/state machinery
#      unchanged: which source fired is irrelevant past that point.
#
# ---------------------------------------------------------------------------
# Deliberate behaviour change, per request (reverts part of item 26)
# ---------------------------------------------------------------------------
#  35. A +R THIS SCRIPT DID NOT PUSH ITSELF IS NEVER TIMED, PERIOD. Item 26
#      made ANY +R on a managed channel -- however it got there -- start a
#      removal countdown, on the reasoning that +R on a managed channel
#      should always be temporary. Per request, that is reverted: only a
#      +R this script's OWN pushmode call actually put on the channel is
#      tracked and timed for removal. A +R set any other way -- an op by
#      hand, another script, one already sitting on the channel at
#      (re)join/reload -- is left completely alone: no ownership claim, no
#      timer, no state record, and no log line beyond noting that it was
#      seen. This restores the item-3/23 behaviour for the "someone else's
#      +R" case specifically, while everything item 26 also touched that is
#      NOT about foreign +R -- escalation, the long-kicker duration, the
#      "never push twice" guard, -R always being logged via
#      on_mode_restrict_off -- is unchanged.
#
#      Concretely, four paths stopped claiming/timing untracked +R:
#        - on_mode_restrict_on's "unrelated +R" branch (an op/another
#          script sets +R with nothing of ours pending) -- no longer calls
#          st_put/arm_timer at all.
#        - on_mode_restrict_on's deferred-collision branch (someone else's
#          +R lands while this script's own push for a kick is being held
#          by push_delay_seconds) -- the held push is still cancelled (no
#          duplicate +R), but their +R is no longer adopted and timed; it
#          is simply left alone, same as any other foreign +R.
#        - deferred_fire's "already on when our push came due" branch --
#          same change: don't push a duplicate, and don't time theirs either.
#        - trigger()'s "already +R but nothing tracking it" branch and
#          resync()'s "+R found on (re)join/reload with nothing tracking
#          it" branch -- both now leave it alone instead of claiming it.
#      external_restrict_seconds (the 45m foreign-+R timeout this reverts)
#      is removed as dead config along with its validation, since nothing
#      reads it any more.
#
#      Untouched: a +R this script DID push itself (deferred_fire's success
#      path) is tracked and timed exactly as before, including escalation,
#      the long-kicker duration, and extend_to lengthening an
#      already-OWNED timer for a long-kicker kick. .autorestrict status
#      will now show more channels as "not tracked" whenever +R there was
#      set by something other than this script -- that is expected, not a
#      regression: ops can still remove it by hand (.mode $chan -R, or
#      .autorestrict off refuses with that same suggestion for an untracked
#      channel, as it always did).
#  36. ANY +R IS TIMED AGAIN, PER REQUEST (reverts item 35). A +R this script
#      did not push itself -- an op by hand, another script, one found on
#      (re)join/reload, or one that lands while our own push is held -- is
#      now claimed and timed for removal via claim_foreign(): 15m
#      (restrict_seconds) normally, 45m (long_restrict_seconds) when the
#      setter matches long_kicker_masks (*!*@trusted.example, i.e. trustedop). Where
#      the setter is unknown (resync) it gets the normal 15m. The TRIGGER
#      (what makes this script push a fresh +R) is unchanged. Escalation is
#      unchanged. Earlier "left alone" comments/help text for item 35 are
#      superseded by this item.
#
#  37. ALWAYS 45 MINUTES, PER REQUEST. restrict_seconds raised 15m -> 45m
#      (900 -> 2700), and its invalid-value fallback with it, so every +R is
#      timed for 45m whoever caused it: a kick, a +R set by hand, one found
#      on (re)join. Any "15m" in the older items above and in comments below
#      is history. What triggers a +R is unchanged: bans still do not.
#
#  38. NO MORE SPECIAL HOSTS, PER REQUEST. long_kicker_masks,
#      long_restrict_seconds and long_source are gone. A kick or +R from
#      *!*@trusted.example used to reset a running countdown to a full 45m; it is
#      now treated like anyone else's. Older items that mention a "long
#      kicker" are history.
#
#  39. ONLY BANS TRIGGER +R, PER REQUEST (replaces items 30-34, 37 and 38).
#        - "bind mode - * +b" (on_mode_ban) is back and is the only
#          trigger: 45m for a ban set by long_ban_masks (*!*@trusted.example,
#          i.e. trustedop), 15m for a ban set by anyone else, the bot itself
#          included. Modes sent by a server (netjoin) are ignored.
#        - Both times are set in minutes, at the top of this file or with
#          !restricttime / .autorestrict time (time_flags: masters only).
#          A time set by command is saved in times_file together with the
#          number this file had then; once the file has another number, the
#          file wins and the saved one is dropped.
#        - No waiting: +R is pushed in the same event and flushed to the
#          server at once (flushmode). If an op types +R in that same
#          second both can go out; the server ignores the second one.
#        - Removed outright: the native kick trigger, the kick-report text
#          path (kick_notice_*), trusted_masks, escalation (escalate_*,
#          last_off) and the held push (push_delay_seconds, deferred).
#        - Unchanged: a +R set by hand or by another script is still timed
#          for removal after restrict_seconds (item 36).
#      Everything about kicks above, and the two sections below, is history.
#
#  40. AUDIT AFTER ITEM 39. Fixed:
#        (a) expire forgot the +R as soon as -R was queued. A -R that got
#            lost (deop, split) left the channel +R with no countdown. The
#            record now stays until -R is seen, and -R is sent again every
#            retry_seconds until then.
#        (b) A ban while our -R was still on its way got no +R: the channel
#            still looked +R. Such a ban now pushes a new +R behind the -R
#            (lifting).
#        (c) A +R set through the bot itself -- another script, .mode on the
#            partyline -- was taken for our own and never timed.
#        (d) .autorestrict off sent -R again a second later when the server
#            was slow, and said "queued" also when the bot had no op.
#        (e) Loading the file could overwrite or unset GLOBAL variables of
#            other scripts (k, v, u, b, err, and any with the name of a
#            setting here): in "namespace eval", Tcl's set and unset fall
#            back to a global of that name. Every variable is now declared
#            with "variable" and the load-time loops run inside procs.
#        (f) Removed: branches for "not ours" records, which nothing has
#            written since item 36, unreachable checks in .autorestrict off,
#            and the second copy of the record checks in st_load.
#        (g) restrict_channels with nothing but invalid names became an empty
#            list, which means EVERY channel. It now means no channel.
#
#  41. THE WAIT BEFORE +R IS BACK, PER REQUEST. Item 39 had removed it, and
#      trustedop sets +R by hand in the same second as the ban: both went out.
#      A ban now holds the +R for push_delay_seconds (2). A +R that someone
#      else sets meanwhile cancels ours and is timed as that ban asks (45m
#      or 15m). More bans during the wait do not make it longer; the
#      longest time counts. A .rehash during the wait does not lose the +R.
##############################################################################

# ---------------------------------------------------------------------------
# Latest pass: duplicate +R race, trusted.example kicks
# ---------------------------------------------------------------------------
#   - DUPLICATE +R: an op (trustedop) sets +R in the same second as the kick, but
#     the bot's live mode view cannot see it yet at kick time, so it pushed a
#     second +R right behind it. The push is now HELD push_delay_seconds and
#     the live mode is re-checked right before it goes out; a +R from someone
#     else arriving during the hold cancels ours (no duplicate) -- per item
#     35 above, theirs is no longer adopted and timed, just left alone.
#   - push_delay_seconds shortened 3 -> 1 (the enforced floor) at the user's
#     request, for a snappier +R after a qualifying kick. This narrows the
#     window described above: a hand-set +R whose echo arrives more than
#     ~1s after the kick will no longer be caught by the deferred($c) check
#     before this script's own push fires, so the two can land as two
#     separate, genuinely duplicate +R's on the wire in that case -- rarer
#     at 1s than at 3s, but not impossible. If duplicate +R's start showing
#     up in the log again, raise this back up.
#   - Kicks from long_kicker_masks (*!*@trusted.example) always get
#     long_restrict_seconds (45m); if a shorter countdown is already running
#     it is lengthened (never shortened).
#   - A +R set by someone else that is not part of a kick we are handling is
#     no longer tracked or timed by this script at all (item 35).
#   - Escalation is unchanged: a kick within escalate_window_seconds of the
#     last -R is 45m, otherwise restrict_seconds (see below).
##############################################################################

# ---------------------------------------------------------------------------
# Config tuning, per request
# ---------------------------------------------------------------------------
#   - restrict_seconds (normal +R duration) raised 5m -> 15m (300 -> 900).
#     Its invalid-value fallback was raised to match, so a bad config value
#     forces the new default rather than reverting to the old one.
#   - push_delay_seconds' invalid-value fallback corrected 3 -> 1 to match
#     the enforced floor and the value actually in effect since the "Latest
#     pass" section above shortened it -- the fallback had been left at the
#     old default, so an out-of-range config value would have silently
#     landed back on 3s instead of the intended 1s.
##############################################################################

# saved data lives in <eggdrop>/data, see datadir.tcl
source [file join [file dirname [file normalize [info script]]] datadir.tcl]
namespace eval ::autorestrict {

    # A time in whole minutes as a plain number, or "" if it is not one.
    proc read_minutes {s} {
        if {![regexp {^[0-9]{1,6}$} $s]} { return "" }
        set n [scan $s %d]   ;# Tcl itself would read 010 as octal
        if {$n < 1 || $n > 1440} { return "" }
        return $n
    }

    # The two times in use, in seconds: long_restrict_seconds for bans by
    # trustedop; restrict_seconds for any other ban and for a +R that someone
    # sets by hand (item 36). Only set through here.
    proc set_minutes {who n} {
        variable restrict_seconds
        variable long_restrict_seconds
        if {$who eq "trustedop"} {
            set long_restrict_seconds [expr {$n * 60}]
        } else {
            set restrict_seconds [expr {$n * 60}]
        }
    }

    # Start with the numbers at the top of this file; times_load, near the
    # bottom, then applies the ones that were set by command.
    proc file_times {} {
        variable trustedop_ban_minutes
        variable other_ban_minutes
        variable file_minutes
        foreach {who var def} {trustedop trustedop_ban_minutes 45 other other_ban_minutes 15} {
            set n [read_minutes [set $var]]
            if {$n eq ""} {
                putlog "\[autorestrict\] $var must be a whole number from 1 to\
                    1440; using $def."
                set n $def
            }
            set file_minutes($who) $n
            set_minutes $who $n
        }
    }
    file_times

    # !restricttime: everyone can see the times, these GLOBAL flags (any one
    # of them) may change them. Empty = nobody, in the channel.
    variable time_trigger "!restricttime"
    variable time_flags   "nm"
    variable times_file   [file join [::datadir::dir restrict] autorestrict.times]

    # A ban set by one of these hosts gets trustedop_ban_minutes (item 39). Each
    # entry is a glob matched case-insensitively against "nick!user@host"
    # and "user@host". An empty list means every ban gets other_ban_minutes.
    variable long_ban_masks {}

    # Seconds between a ban and our +R (item 41), 0 to 30. 0 = at once, and
    # then a +R that an op sets in the same second goes out twice.
    variable push_delay_seconds 2

    # Which channels this script manages. A LIST of channels limits it to
    # those (matched case-insensitively, rfc1459); an EMPTY list means
    # every channel the bot is on. The comment here used to describe the
    # empty-list behaviour while the value below was already a one-channel
    # list, which reads as though the default were bot-wide. It is not.
    variable restrict_channels {#mafia #yourchannel}

    # How often expire retries when it cannot act (bot deopped, split, off
    # the channel), and how long it keeps trying before giving up. "0
    # disables it" convention: expire's give-up check is only ever
    # `$max_overdue_secs > 0 && ...`, so 0 here does not mean "give up
    # immediately" -- it means never give up, and expire retries forever
    # every retry_seconds until it can act. Documented here because that
    # reading is the opposite of what "0" suggests at a glance.
    variable retry_seconds 60
    variable max_overdue_secs 86400   ;# 24h past the deadline; 0 = never give up

    # Minimum seconds between "cannot act on $chan" log lines per channel.
    variable warn_cooldown 300

    # Where ownership/deadline state is mirrored to disk so it survives a
    # full bot restart, not just a re-source. Relative paths are relative
    # to the eggdrop process's working directory.
    variable state_file [file join [::datadir::dir restrict autorestrict.state*] autorestrict.state]

    # --- public !restricthelp command ------------------------------------
    #
    # .autorestrict is partyline and master-flag only, and !restricttime
    # only shows the times. A channel user who gets hit with +R has no way to
    # ask the bot anything about it -- this is that answer, in-channel.
    # Kept in this file (rather than a separate script) so the help text
    # can read help_menu's numbers straight out of the SAME namespace
    # variables the rest of the script actually runs on: editing
    # restrict_seconds, long_ban_masks, etc. and rehashing changes what
    # !restricthelp says immediately, with nothing else to keep in sync.
    variable help_trigger  "!restricthelp"
    variable help_flags    "-|-"      ;# who may use it: -|- everyone
    variable help_output   "notice"   ;# notice | msg | channel

    # Rate limiting for !restricthelp. Deliberately separate from
    # warn_cooldown above: warn_cooldown throttles this script's OWN log
    # lines per channel, keyed on the channel; this throttles a USER
    # spamming the help command, keyed on the caller. Conflating them
    # would mean a channel full of people asking for help once each could
    # still trip a per-channel log cooldown meant for repeated failures.
    variable help_ratelimit_secs         15
    variable help_ratelimit_scope        "both"   ;# global | percmd | both
    variable help_ratelimit_cleanup_secs 3600
    variable help_ratelimit_maxentries   5000

    # help_last_global: id -> unixtime of last !restricthelp use (any topic)
    # help_last_percmd: id,bucket -> unixtime of last use of that bucket,
    #   where bucket is a REAL topic name, "(index)" for the bare command,
    #   or "(unknown)" for anything unrecognised. It is deliberately not
    #   the raw argument -- see the bucket-resolution comment in cmd_help
    #   for why keying an array on unbounded user input is a memory bug.
    variable help_last_global
    variable help_last_percmd
    if {![array exists help_last_global]} { array set help_last_global {} }
    if {![array exists help_last_percmd]} { array set help_last_percmd {} }

    # --- internal state, keyed by CASEFOLDED channel -------------------
    #
    # state($c) = {chan owned deadline retries started}
    #   chan     -- the channel name as the server presents it
    #   owned    -- always 1. A record means "+R is on and being timed",
    #               whoever set it (item 36). Kept so that the on-disk
    #               format does not change shape.
    #   deadline -- unixtime the -R is due (absolute, so it survives a
    #               reload, a rejoin, and a retry loop)
    #   retries  -- consecutive failed expire attempts
    #   started  -- unixtime this +R episode began; lengthen compares it
    #               with the deadline to see how long it already got.
    variable state
    variable timer_id    ;# timer_id($c) utimer id of the pending -R, if any
    variable resync_id   ;# resync_id($c) utimer id of the pending post-join resync
    variable warn_time   ;# warn_time($c) unixtime of the last warning log

    # pending($c) -- set the instant this script queues a +R push for a
    # channel, cleared once the server echoes the mode back (or on
    # failure/timeout). chan_has_mode only reflects CONFIRMED server
    # state, so it lags a queued pushmode by up to a network round trip.
    # When several bans land together (MODE +bbb), every one of them would
    # otherwise see "+R is off" via chan_has_mode and push +R again. It is
    # a purely in-memory guard against the script racing ITSELF.
    variable pending

    # held($c) = {chan dur why id}: a ban asked for +R and it goes out when
    # the utimer "id" fires (item 41). Kept across a reload, see start.
    variable held
    if {![array exists held]} { array set held {} }

    # lifting($c) -- unixtime our last -R went out, until the server echoes
    # it. A ban in between needs a new +R although the channel still looks
    # +R (item 40b).
    variable lifting

    # --- config validation ---------------------------------------------
    # The two times are checked where they are read, above. retry_seconds 0
    # would make the retry path run every second.
    if {[catch { llength $long_ban_masks }]} {
        putlog "\[autorestrict\] long_ban_masks is not a valid list; forcing\
            an empty list (every ban gets the normal time)."
        set long_ban_masks {}
    }
    if {![string is integer -strict $push_delay_seconds]
            || $push_delay_seconds < 0 || $push_delay_seconds > 30} {
        putlog "\[autorestrict\] invalid push_delay_seconds; forcing 2."
        set push_delay_seconds 2
    }
    if {![string is integer -strict $retry_seconds] || $retry_seconds < 5} {
        putlog "\[autorestrict\] invalid retry_seconds; forcing 60."
        set retry_seconds 60
    }
    if {![string is integer -strict $max_overdue_secs] || $max_overdue_secs < 0} {
        putlog "\[autorestrict\] invalid max_overdue_secs; forcing 86400."
        set max_overdue_secs 86400
    }
    if {![string is integer -strict $warn_cooldown] || $warn_cooldown < 0} {
        putlog "\[autorestrict\] invalid warn_cooldown; forcing 300."
        set warn_cooldown 300
    }
    if {[string trim $state_file] eq ""} {
        putlog "\[autorestrict\] empty state_file; forcing autorestrict.state."
        set state_file [file join [::datadir::dir restrict] autorestrict.state]
    }
    # --- !restricthelp config validation --------------------------------
    if {[string trim $help_trigger] eq "" || [string length $help_trigger] > 32
            || [regexp {[[:cntrl:][:space:]]} $help_trigger]
            || ![string match "!*" $help_trigger]} {
        putlog "\[autorestrict\] invalid help_trigger; forcing !restricthelp."
        set help_trigger "!restricthelp"
    }
    if {$help_output ni {channel msg notice}} {
        putlog "\[autorestrict\] invalid help_output \"$help_output\"; forcing notice."
        set help_output "notice"
    }
    if {$help_ratelimit_scope ni {global percmd both}} {
        putlog "\[autorestrict\] invalid help_ratelimit_scope; forcing both."
        set help_ratelimit_scope "both"
    }
    if {![string is integer -strict $help_ratelimit_secs] || $help_ratelimit_secs < 0} {
        putlog "\[autorestrict\] invalid help_ratelimit_secs; forcing 15."
        set help_ratelimit_secs 15
    }
    if {![string is integer -strict $help_ratelimit_cleanup_secs]
            || $help_ratelimit_cleanup_secs < 60} {
        putlog "\[autorestrict\] invalid help_ratelimit_cleanup_secs; forcing 3600."
        set help_ratelimit_cleanup_secs 3600
    }
    if {![string is integer -strict $help_ratelimit_maxentries]
            || $help_ratelimit_maxentries < 100} {
        putlog "\[autorestrict\] invalid help_ratelimit_maxentries; forcing 5000."
        set help_ratelimit_maxentries 5000
    }

    # --- (re)load cleanup ----------------------------------------------
    #
    # NOTE: "array set a {}" is a MERGE and does not clear an existing
    # array. Pending timers must also be killed by hand or they fire on
    # the old schedule, and their ids -- once recycled by Eggdrop -- can
    # be handed to killutimer and take out another script's timer.
    #
    # state is deliberately PRESERVED: a +R this script is timing outlives
    # a reload, and forgetting we're timing it is what stranded the mode
    # before. resync_all (called at the bottom) re-arms the countdowns
    # from the stored deadlines.

    # Kill by id where we have ids, then sweep the CORE utimer table by
    # command name as well. The id table only exists in this namespace, so
    # it is empty in a fresh interpreter and can be stale after a partial
    # reload -- the core's own table is the authority, and every timer this
    # script arms runs a command starting with ::autorestrict::, which no
    # other script emits. This is what catches the post-join resync timers
    # that item 13 leaked; they were never in any id table at all.
    proc kill_timers {} {
        variable timer_id
        foreach {c id} [array get timer_id] { catch { killutimer $id } }
        foreach u [utimers] {
            if {[string match "::autorestrict::*" [lindex $u 1]]} {
                catch { killutimer [lindex $u 2] }
            }
        }
    }
    kill_timers

    array unset timer_id
    array set timer_id {}

    array unset resync_id
    array set resync_id {}

    array unset warn_time
    array set warn_time {}

    # pending($c) is normally cleared by the +R echo or by a 5s utimer --
    # and that utimer was just swept. If the echo never comes (the server
    # refused the mode, the bot was deopped), pending stayed 1 for good and
    # trigger refused every later ban on that channel until a restart.
    array unset pending
    array set pending {}
    array unset lifting
    array set lifting {}

    # Only load from disk on a genuinely fresh interpreter (real bot
    # restart). If "state" already exists, this is a re-source/rehash and
    # the in-memory copy is more current than whatever was last flushed.
    # (st_load isn't defined yet at this point in the file, so just flag
    # it here; the actual load happens near the bottom, right before
    # resync_all.)
    variable need_state_load [expr {![info exists state]}]
    if {$need_state_load} { array set state {} }

    #-------------------------------------------------------------------
    # Casefold a channel name (rfc1459) so #Mafia and #mafia are one
    # channel with one countdown, not two.
    #-------------------------------------------------------------------
    proc casefold {s} {
        return [string map [list "\[" "\{" "\]" "\}" "\\" "|" "~" "^"] \
            [string tolower $s]]
    }

    #-------------------------------------------------------------------
    # Should this channel be managed by the script?
    #-------------------------------------------------------------------
    proc channel_allowed {chan} {
        variable restrict_channels
        if {[llength $restrict_channels] == 0} { return 1 }
        set c [casefold $chan]
        foreach w $restrict_channels {
            if {[casefold $w] eq $c} { return 1 }
        }
        return 0
    }

    #-------------------------------------------------------------------
    # Was this ban set by one of the hosts that get the long time (trustedop)?
    #-------------------------------------------------------------------
    proc long_ban_source {nick uhost} {
        variable long_ban_masks
        foreach m $long_ban_masks {
            if {[string match -nocase $m "${nick}!${uhost}"]} { return 1 }
            if {[string match -nocase $m $uhost]} { return 1 }
        }
        return 0
    }

    proc clear_pending {c} {
        variable pending
        catch { unset pending($c) }
    }

    #-------------------------------------------------------------------
    # Does the channel actually have mode $m set right now?
    #   1  = yes, 0 = no, -1 = cannot tell (bot not on the channel)
    # This is the reconciliation the old version never did.
    #-------------------------------------------------------------------
    proc chan_has_mode {chan m} {
        if {![validchan $chan] || ![botonchan $chan]} { return -1 }
        if {[catch { getchanmode $chan } modes]} { return -1 }
        # "+tnR", or "+tnkl key 50" -- flags are the first word.
        set flags [lindex [split [string trim $modes]] 0]
        if {$flags eq ""} { return -1 }
        if {[string index $flags 0] eq "+"} {
            set flags [string range $flags 1 end]
        }
        return [expr {[string first $m $flags] >= 0}]
    }

    #-------------------------------------------------------------------
    # State accessors. Everything is keyed on the casefolded name; the
    # server's own spelling is carried inside the record for mode calls.
    #-------------------------------------------------------------------
    proc state_record_valid {v} {
        variable max_overdue_secs
        variable restrict_seconds
        variable long_restrict_seconds
        if {[llength $v] != 5} { return 0 }
        lassign $v chan owned deadline retries started
        if {![valid_chan_name $chan]} { return 0 }
        if {$owned ne "1"} { return 0 }
        if {![string is integer -strict $deadline] || $deadline < 0} { return 0 }
        if {![string is integer -strict $retries] || $retries < 0 || $retries > 1000000} { return 0 }
        if {![string is integer -strict $started] || $started < 0} { return 0 }
        set now [unixtime]
        # A live in-memory record may legitimately be overdue, but a
        # deadline cannot be absurdly far in the future. This also protects
        # against stale/mutated state surviving a rehash. Bounded by
        # the longer of the two durations this script can set.
        set longest [expr {max($restrict_seconds, $long_restrict_seconds)}]
        set max_deadline [expr {$now + $longest + $max_overdue_secs + 86400}]
        if {$deadline > $max_deadline} { return 0 }
        if {$started > $now + 86400} { return 0 }
        return 1
    }

    proc st_get {chan} {
        variable state
        set c [casefold $chan]
        if {![info exists state($c)]} { return {} }
        set v $state($c)
        if {![state_record_valid $v]} {
            putlog "\[autorestrict\] dropping malformed in-memory state for $chan."
            catch { cancel_timer $chan }
            unset state($c)
            st_save
            return {}
        }
        return $v
    }

    # Both accessors now write the state file only when the record
    # actually changed. They used to call st_save unconditionally, and
    # trigger re-recorded the identical "not ours" record on every kick
    # while an operator's +R was up -- so a kick flood became one
    # create-temp-file-and-rename per kick. Same for st_clear on a
    # channel that was not being tracked, which -R floods hit.
    proc st_put {chan owned deadline retries started} {
        variable state
        set c   [casefold $chan]
        set rec [list $chan $owned $deadline $retries $started]
        if {[info exists state($c)] && $state($c) eq $rec} { return }
        set state($c) $rec
        st_save
    }

    proc st_clear {chan} {
        variable state
        set c [casefold $chan]
        if {![info exists state($c)]} { return }
        unset state($c)
        st_save
    }

    #-------------------------------------------------------------------
    # Mirror "state" to disk (tab-separated, one channel per line) so a
    # real bot restart -- not just a re-source -- has something to
    # resync_all from. Written to a temp file and renamed into place so
    # a crash mid-write can't leave a half-written file behind.
    #-------------------------------------------------------------------
    proc st_save {} {
        variable state
        variable state_file
        set tmp ""
        if {[catch {
            # O_EXCL + mode 0600 instead of a plain "w". The temp name is
            # predictable and lives in the bot's working directory, so on a
            # shared host another local account could pre-plant a symlink
            # there and have the bot write through it. EXCL refuses to open
            # an existing path -- including a symlink -- so the worst case
            # is a logged failure, not a clobbered file. Same defense as
            # mafia.tcl's save_db and melons_poems.tcl's save_state.
            set fh [::datadir::temp $state_file tmp]
            foreach {c v} [array get state] {
                # v = {chan owned deadline retries started}; tab-joined,
                # channel names can't contain tabs.
                puts $fh [join $v "\t"]
            }
            close $fh
            ::datadir::commit $tmp $state_file
        } err]} {
            putlog "\[autorestrict\] warning: couldn't save state to\
                $state_file: $err"
            catch { close $fh }
            catch { file delete -- $tmp }
        }
    }

    #-------------------------------------------------------------------
    # Load "state" from disk. Only meaningful right after a fresh
    # interpreter start, before anything has mutated the array; called
    # near the bottom of this file once st_put/st_clear exist.
    #-------------------------------------------------------------------
    # SECURITY: this is the read-side mirror of st_save's symlink defense
    # and it had none of it. The path is predictable and lives in the
    # bot's working directory, so the same local account st_save guards
    # against could point it at /dev/zero (unbounded read -> the bot OOMs
    # at every start) or a writerless FIFO (the open blocks forever,
    # wedging the single-threaded event loop before the script finishes
    # loading), and every field was fed straight into the state array
    # unchecked. A non-numeric or far-future deadline was the worst of
    # those: expire's max_overdue_secs give-up test compares against it,
    # so garbage there meant a channel retried forever, and a bogus
    # channel name went on to be handed to pushmode.
    #
    # Four layers: [file type] (lstat) refuses a symlink; NONBLOCK makes
    # a FIFO raced into place after that check return instead of hang;
    # the read is capped; and every record is validated field by field,
    # with bad records dropped and counted rather than loaded.
    proc st_load {} {
        variable state
        variable state_file

        if {![file exists $state_file]} { return }
        if {[catch { file type $state_file } ftype] || $ftype ne "file"} {
            putlog "\[autorestrict\] refusing state at $state_file --\
                not a regular file ($ftype)."
            return
        }
        if {[catch { file size $state_file } fsize] || $fsize > 262144} {
            putlog "\[autorestrict\] refusing state at $state_file --\
                file is missing/unreadable or larger than 256KiB\
                ([::datadir::keep_damaged $state_file])."
            return
        }
        if {[catch {
            set fh [open $state_file {RDONLY NONBLOCK}]
            fconfigure $fh -blocking 1
            set data [read $fh 262144]
            close $fh
        } err]} {
            catch { close $fh }
            putlog "\[autorestrict\] warning: couldn't read $state_file:\
                $err ([::datadir::keep_damaged $state_file])"
            return
        }

        set n 0
        set bad 0
        foreach line [split $data "\n"] {
            if {[string trim $line] eq ""} { continue }
            set v [split $line "\t"]
            if {![state_record_valid $v]} { incr bad ; continue }
            set state([casefold [lindex $v 0]]) $v
            incr n
            if {$n >= 512} { break }
        }
        if {$bad > 0} {
            putlog "\[autorestrict\] ignored $bad malformed record(s) in\
                $state_file ([::datadir::keep_damaged $state_file])"
        }
    }

    # A channel name this script is willing to act on: a normal IRC
    # channel token, no spaces, commas or control characters, and short
    # enough to be real. Used to validate anything read back from disk
    # before it can reach pushmode.
    proc valid_chan_name {chan} {
        if {[string length $chan] < 2 || [string length $chan] > 64} { return 0 }
        if {![string match {[#&+!]*} $chan]} { return 0 }
        if {[regexp {[[:cntrl:][:space:],]} $chan]} { return 0 }
        return 1
    }

    # restrict_channels is a user-editable list and is consumed directly
    # from event handlers. Validate it once at load time so a malformed list
    # cannot turn every mode/join path into a Tcl error. Entries are
    # exact channel names (case-insensitive), not glob patterns.
    proc check_channels {} {
        variable restrict_channels
        if {[catch { llength $restrict_channels }]} {
            putlog "\[autorestrict\] restrict_channels is not a valid list;\
                forcing an empty list (manage every channel)."
            set restrict_channels {}
            return
        }
        set clean {}
        set bad 0
        foreach ch $restrict_channels {
            set ch [string trim $ch]
            if {[valid_chan_name $ch]} { lappend clean $ch } else { incr bad }
        }
        if {$bad > 0} {
            putlog "\[autorestrict\] dropped $bad invalid channel entr(y/ies)\
                from restrict_channels."
        }
        if {[llength $clean] > 128} {
            putlog "\[autorestrict\] restrict_channels has more than 128\
                entries; keeping the first 128."
            set clean [lrange $clean 0 127]
        }
        # An empty list means "every channel", so a list with only bad
        # names must not become one.
        if {$bad > 0 && ![llength $clean]} {
            putlog "\[autorestrict\] no valid channel is left in\
                restrict_channels, so NO channel is managed."
            set clean [list "#"]
        }
        set restrict_channels $clean
    }
    check_channels

    proc st_owned {chan} {
        return [expr {[llength [st_get $chan]] > 0}]
    }

    #-------------------------------------------------------------------
    # Rate-limited warning, so a ban flood against an unopped bot can't
    # be turned into unbounded log volume.
    #-------------------------------------------------------------------
    # Everything that reaches putlog from the network (nicks, ban masks)
    # goes through here first. The IRC server should never relay a control
    # character in either, but the logfile is a text file read by other
    # tools and every other string this bot logs is sanitized.
    proc logsafe {s {maxlen 63}} {
        regsub -all {[[:cntrl:]]} $s "" s
        return [string range $s 0 $maxlen]
    }

    proc warn {chan msg} {
        variable warn_time
        variable warn_cooldown

        set c [casefold $chan]
        set now [unixtime]
        if {[info exists warn_time($c)] \
                && ($now - $warn_time($c)) < $warn_cooldown} {
            return
        }
        set warn_time($c) $now
        putlog "\[autorestrict\] $msg"
    }

    #-------------------------------------------------------------------
    # Cancel any pending -R timer for $chan, if one exists.
    #-------------------------------------------------------------------
    proc cancel_timer {chan} {
        variable timer_id
        set c [casefold $chan]
        if {[info exists timer_id($c)] && $timer_id($c) ne ""} {
            catch { killutimer $timer_id($c) }
            unset timer_id($c)
        }
    }

    #-------------------------------------------------------------------
    # (Re)arm the -R timer for $chan to fire at absolute time $deadline.
    #-------------------------------------------------------------------
    proc arm_timer {chan deadline} {
        variable timer_id
        cancel_timer $chan
        set secs [expr {$deadline - [unixtime]}]
        if {$secs < 1} { set secs 1 }
        set timer_id([casefold $chan]) \
            [utimer $secs [list ::autorestrict::expire $chan]]
    }

    #-------------------------------------------------------------------
    # A ban was set: turn +R on for $chan for $dur seconds. If +R is already
    # on it is never pushed again, only its countdown may be lengthened.
    # "why" is a fragment appended to the log line. The push waits
    # push_delay_seconds and then comes through here once more, with
    # waited 1, so that everything is looked at again (item 41).
    #
    # Every decision here is made against the CHANNEL'S REAL MODE, not
    # against a private flag that could have drifted.
    #-------------------------------------------------------------------
    proc trigger {chan dur why {waited 0}} {
        variable pending
        variable lifting
        variable push_delay_seconds

        if {![channel_allowed $chan]} { return }
        if {![validchan $chan]} { return }

        set is_on [chan_has_mode $chan R]
        if {$is_on == -1} {
            warn $chan "can't act on $chan -- bot is not on the channel."
            return
        }

        # Our -R is on its way, so +R is about to go: push a new one behind it.
        set c [casefold $chan]
        if {$is_on && [info exists lifting($c)] \
                && ([unixtime] - $lifting($c)) < 5} {
            set is_on 0
        }

        if {$is_on} {
            if {[st_owned $chan]} {
                lengthen $chan $dur $why
            } else {
                # On, but nothing is timing it (item 36): time it.
                claim_foreign $chan $why $dur
            }
            return
        }

        # Our push went out but the server has not echoed it yet.
        if {[info exists pending($c)]} {
            lengthen $chan $dur $why
            return
        }
        if {!$waited && $push_delay_seconds > 0} {
            hold $chan $dur $why
        } else {
            push_restrict $chan $dur $why
        }
    }

    #-------------------------------------------------------------------
    # Item 41: push +R in push_delay_seconds. A ban during the wait starts
    # no second one; the longer time of the two counts.
    #-------------------------------------------------------------------
    proc hold {chan dur why} {
        variable held
        variable push_delay_seconds
        set c [casefold $chan]
        if {[info exists held($c)]} {
            if {$dur > [lindex $held($c) 1]} {
                set held($c) [list $chan $dur $why [lindex $held($c) 3]]
            }
            return
        }
        set held($c) [list $chan $dur $why \
            [utimer $push_delay_seconds [list ::autorestrict::held_fire $c]]]
    }

    # Take the waiting +R of a channel out: {chan dur why id}, or "" if none.
    proc take_held {c} {
        variable held
        if {![info exists held($c)]} { return "" }
        set v $held($c)
        unset held($c)
        catch { killutimer [lindex $v 3] }
        return $v
    }

    # The wait is over.
    proc held_fire {c} {
        variable held
        if {![info exists held($c)]} { return }
        lassign $held($c) chan dur why
        # Not take_held: this timer is gone, its id may be another one's.
        unset held($c)
        trigger $chan $dur $why 1
    }

    #-------------------------------------------------------------------
    # Push +R now and start its countdown.
    #-------------------------------------------------------------------
    proc push_restrict {chan dur why} {
        variable pending

        if {![botisop $chan]} {
            warn $chan "can't set +R on $chan -- bot is not opped there.\
                Will retry on the next ban."
            return
        }
        set c [casefold $chan]
        set pending($c) 1
        if {[catch { pushmode $chan +R } err]} {
            putlog "\[autorestrict\] pushmode +R failed on $chan: $err"
            clear_pending $c
            return
        }
        # Send it now, not when the bot next empties its mode queue.
        catch { flushmode $chan }
        utimer 5 [list ::autorestrict::clear_pending $c]

        set now [unixtime]
        set deadline [expr {$now + $dur}]
        # A previous +R of ours was never confirmed (lag): keep its time if
        # that is the longer one.
        if {[st_owned $chan]} {
            set deadline [expr {max($deadline, [lindex [st_get $chan] 2])}]
        }
        st_put $chan 1 $deadline 0 $now
        arm_timer $chan $deadline
        putlog "\[autorestrict\] +R set on $chan${why}; due off in\
            [expr {($deadline - $now) / 60}]m"
    }

    #-------------------------------------------------------------------
    # A ban came while +R was already on and timed. Lengthen a shorter
    # countdown to $dur from now. One that already got $dur or more is left
    # alone, so a row of bans does not keep pushing the end back -- unless
    # it is overdue (the bot could not lift it yet).
    #-------------------------------------------------------------------
    proc lengthen {chan dur why} {
        set v [st_get $chan]
        if {![llength $v]} { return 0 }
        lassign $v - - deadline - started
        if {$deadline > [unixtime] && ($deadline - $started) >= $dur} {
            return 0
        }
        return [extend_to $chan $dur $why]
    }

    #-------------------------------------------------------------------
    # Lengthen a running countdown so it is due off $dur seconds from now.
    # Never shortens. Returns 1 if it changed anything.
    #-------------------------------------------------------------------
    proc extend_to {chan dur {why ""}} {
        set v [st_get $chan]
        if {![llength $v]} { return 0 }
        set deadline [expr {[unixtime] + $dur}]
        if {$deadline <= [lindex $v 2]} { return 0 }
        st_put $chan 1 $deadline 0 [lindex $v 4]
        arm_timer $chan $deadline
        putlog "\[autorestrict\] +R on $chan lengthened; now due off in\
            [expr {$dur / 60}]m${why}"
        return 1
    }

    #-------------------------------------------------------------------
    # Item 36: adopt a +R this script did NOT push and time it for removal.
    # For restrict_seconds, or for $dur when a ban is the reason. Never
    # pushes anything -- it only claims and arms the -R countdown. No-op if
    # already owned/timed.
    #-------------------------------------------------------------------
    proc claim_foreign {chan {why ""} {dur 0}} {
        variable restrict_seconds
        if {[st_owned $chan]} { return 0 }
        set now [unixtime]
        if {$dur <= 0} { set dur $restrict_seconds }
        st_put $chan 1 [expr {$now + $dur}] 0 $now
        arm_timer $chan [expr {$now + $dur}]
        putlog "\[autorestrict\] +R on $chan not pushed by this script; timing\
            it anyway; due off in [expr {$dur / 60}]m${why}"
        return 1
    }

    #-------------------------------------------------------------------
    # Fired by the timer: turn -R back off and clear our state.
    #
    # Unlike the old version this verifies it can actually act, and if it
    # can't it RETRIES rather than clearing the state and stranding the
    # channel in +R with nothing tracking it.
    #-------------------------------------------------------------------
    proc expire {chan} {
        variable timer_id
        variable retry_seconds
        variable max_overdue_secs

        catch { unset timer_id([casefold $chan]) }

        set v [st_get $chan]
        if {![llength $v]} { return }

        if {![validchan $chan]} {
            st_clear $chan
            return
        }

        set now [unixtime]
        set deadline [lindex $v 2]
        set retries  [lindex $v 3]
        set started  [lindex $v 4]

        set is_on [chan_has_mode $chan R]

        # Someone/something already took it off. Nothing to do -- do NOT
        # push a redundant -R.
        if {$is_on == 0} {
            putlog "\[autorestrict\] +R on $chan is already off; clearing state"
            st_clear $chan
            return
        }

        # Can't act: bot is off the channel, split, or deopped. Keep the
        # deadline and try again -- this is the path that used to lose
        # the mode change silently and leave +R on forever.
        if {$is_on == -1 || ![botisop $chan]} {
            if {$max_overdue_secs > 0 \
                    && ($now - $deadline) > $max_overdue_secs} {
                putlog "\[autorestrict\] giving up on removing +R from $chan\
                    -- [expr {($now - $deadline) / 60}]m overdue and still\
                    unable to act. Remove it by hand if it is still set."
                st_clear $chan
                return
            }
            incr retries
            st_put $chan 1 $deadline $retries $started
            if {$retries == 1 || ($retries % 10) == 0} {
                warn $chan "can't remove +R from $chan yet (not opped or not on\
                    channel); retry $retries, trying again every\
                    ${retry_seconds}s."
            }
            arm_timer $chan [expr {$now + $retry_seconds}]
            return
        }

        # Keep the record until on_mode_restrict_off sees the -R. If it never
        # comes, this runs again and sends another one (item 40a).
        st_put $chan 1 $deadline [incr retries] $started
        arm_timer $chan [expr {$now + $retry_seconds}]
        set err [push_lift $chan]
        if {$err ne ""} {
            putlog "\[autorestrict\] pushmode -R failed on $chan: $err;\
                retrying in ${retry_seconds}s"
        } elseif {$retries > 1} {
            warn $chan "-R sent on $chan (try $retries)"
        }
    }

    #-------------------------------------------------------------------
    # Send -R now. Returns "" or the error.
    #-------------------------------------------------------------------
    proc push_lift {chan} {
        variable lifting
        if {[catch { pushmode $chan -R } err]} { return $err }
        catch { flushmode $chan }
        set lifting([casefold $chan]) [unixtime]
        return ""
    }

    #-------------------------------------------------------------------
    # bind mode "* +b" (item 39): a ban was set. The only trigger. The ban's
    # own mask is only used in the log line.
    #-------------------------------------------------------------------
    proc on_mode_ban {nick uhost hand chan mode victim} {
        variable restrict_seconds
        variable long_restrict_seconds
        if {$nick eq ""} { return }  ;# a server replaying bans (netjoin)
        if {![channel_allowed $chan]} { return }
        if {[long_ban_source $nick $uhost]} {
            set dur $long_restrict_seconds
        } else {
            set dur $restrict_seconds
        }
        trigger $chan $dur " (ban on [logsafe $victim 100] by [logsafe $nick])"
    }

    #-------------------------------------------------------------------
    # bind mode "* +R": +R appeared, from ANY source. Our own push is
    # already timed; anyone else's is claimed and timed for the same
    # restrict_seconds (item 36), unless a countdown is running.
    #-------------------------------------------------------------------
    proc on_mode_restrict_on {nick uhost hand chan mode victim} {
        if {![channel_allowed $chan]} { return }
        # The confirmed echo of a +R landing closes the pending window
        # regardless of who set it -- our own push is done either way.
        clear_pending [casefold $chan]
        # Someone was faster than our waiting +R (item 41): ours is dropped,
        # theirs gets the time of the ban.
        set v [take_held [casefold $chan]]
        if {[llength $v]} {
            lassign $v - dur why
            append why " (+R already set by [logsafe $nick])"
            if {[st_owned $chan]} {
                lengthen $chan $dur $why
            } else {
                claim_foreign $chan $why $dur
            }
            return
        }
        # Already being timed, which our own push always is: no second
        # countdown and no restart.
        if {[st_owned $chan]} { return }

        # Any other +R (an op by hand, another script, also through this
        # bot): per item 36, claim and time it.
        claim_foreign $chan " (+R by [logsafe $nick])"
    }

    #-------------------------------------------------------------------
    # bind mode "* -R": someone removed +R by hand -> stop tracking it and
    # drop any pending timer, but do NOT put +R back on.
    #-------------------------------------------------------------------
    proc on_mode_restrict_off {nick uhost hand chan mode victim} {
        variable pending
        variable lifting
        if {![channel_allowed $chan]} { return }
        set c [casefold $chan]
        unset -nocomplain lifting($c)
        # Our own -R, with a new +R of ours right behind it because a ban
        # came in between: the countdown belongs to that +R, keep it.
        if {[isbotnick $nick] && [info exists pending($c)]} { return }
        cancel_timer $chan
        if {[st_owned $chan]} {
            if {[isbotnick $nick]} {
                putlog "\[autorestrict\] -R set on $chan (restriction lifted)"
            } else {
                putlog "\[autorestrict\] +R removed from $chan by\
                    [logsafe $nick]; countdown cancelled, it will not be\
                    reapplied until the next ban"
            }
        }
        st_clear $chan
    }

    #-------------------------------------------------------------------
    # bind join: if the BOT itself (re)joins a channel, reconcile against
    # the channel's real mode instead of wiping our state.
    #
    # The old version cancelled the pending -R and forgot the channel. But
    # channel modes outlive the bot's absence, so after a netsplit the
    # channel was still +R with nothing left to lift it.
    #-------------------------------------------------------------------
    # Replaces any resync already pending for this channel instead of
    # stacking another one. A flapping netsplit fires this bind once per
    # rejoin, and the old version armed an untracked utimer every time --
    # so the queue grew with the flapping, each entry re-running the same
    # reconciliation, and nothing could cancel them (they were in no id
    # table, so not even a rehash cleared them).
    proc arm_resync {chan} {
        variable resync_id
        set c [casefold $chan]
        if {[info exists resync_id($c)]} {
            catch { killutimer $resync_id($c) }
            unset resync_id($c)
        }
        set resync_id($c) [utimer 10 [list ::autorestrict::resync $chan]]
    }

    proc on_join {nick uhost hand chan} {
        if {![isbotnick $nick]} { return }
        if {![channel_allowed $chan]} { return }
        # The mode list isn't populated the instant we join; give the
        # server a moment before reconciling.
        arm_resync $chan
    }

    #-------------------------------------------------------------------
    # Reconcile stored state against the channel's actual mode.
    #-------------------------------------------------------------------
    proc resync {chan} {
        variable resync_id
        # This firing consumed the handle; drop it so the table can't
        # accumulate ids for timers that no longer exist (and so a later
        # arm_resync never hands a recycled id to killutimer, which would
        # kill some other script's timer).
        catch { unset resync_id([casefold $chan]) }

        # No longer a channel this script manages -- an operator has
        # edited restrict_channels since the record was written. Returning
        # here (what this used to do) left the record in "state" forever:
        # resync_all is the only thing that ever revisits it, and it lands
        # right back on this line every time. Nothing armed a timer for it
        # and nothing cleared it, so a channel we still held a timed +R on
        # stayed +R with no countdown -- the exact stranding this script
        # exists to prevent, reached through a config edit rather than a
        # crash -- while ".autorestrict status" went on reporting it as
        # "ours, +R, due off in Nm" off a deadline no timer would ever
        # reach. Drop the record, and say so loudly when it was a timed
        # +R, the same way the max_overdue_secs give-up path does: the
        # mode is now the operator's to lift.
        if {![channel_allowed $chan]} {
            set v [st_get $chan]
            if {[llength $v]} {
                cancel_timer $chan
                st_clear $chan
                putlog "\[autorestrict\] $chan is no longer in\
                    restrict_channels; dropping its state. This script\
                    was timing a +R there and will NOT lift it now --\
                    remove it by hand if it is still set."
            }
            return
        }
        if {![validchan $chan]} { st_clear $chan ; return }

        set v [st_get $chan]
        set is_on [chan_has_mode $chan R]

        if {$is_on == -1} { return }   ;# still can't see it; try later

        # Just after a join the server's mode list may not be here yet, and
        # that looks the same as a channel without any mode. Ask again, for a
        # minute at most, before a running lock is taken for gone.
        variable resync_try
        set c [casefold $chan]
        if {!$is_on && [llength $v] && [string trim [getchanmode $chan]] eq "+" \
                && [incr resync_try($c)] <= 6} {
            arm_resync $chan
            return
        }
        unset -nocomplain resync_try($c)

        if {!$is_on} {
            # Whatever we thought, +R is not set. Nothing to time.
            if {[llength $v]} {
                cancel_timer $chan
                st_clear $chan
                putlog "\[autorestrict\] $chan is not +R; cleared stale state"
            }
            return
        }

        # +R is on but nothing is timing it: time it from now (item 36).
        if {![llength $v]} {
            claim_foreign $chan " (found on (re)join/reload)"
            return
        }

        # Already timed: resume the countdown from the stored absolute
        # deadline.
        set deadline [lindex $v 2]
        arm_timer $chan $deadline
        set left [expr {($deadline - [unixtime]) / 60}]
        if {$left < 0} { set left 0 }
        putlog "\[autorestrict\] resumed +R countdown on $chan; due off in ${left}m"
    }

    proc resync_all {} {
        variable state
        foreach {c v} [array get state] {
            if {[catch { resync [lindex $v 0] } err]} {
                putlog "\[autorestrict\] resync failed for [logsafe [lindex $v 0]]: $err"
            }
        }
    }

    #-------------------------------------------------------------------
    # Times set by command. One line per time that differs from the number
    # at the top of this file: who, minutes, and the file's number then.
    #-------------------------------------------------------------------
    proc times_save {} {
        variable times_file
        variable file_minutes
        variable restrict_seconds
        variable long_restrict_seconds
        set tmp ""
        if {[catch {
            set fh [::datadir::temp $times_file tmp]
            foreach {who secs} [list trustedop $long_restrict_seconds other $restrict_seconds] {
                set n [expr {$secs / 60}]
                if {$n != $file_minutes($who)} {
                    puts $fh "$who\t$n\t$file_minutes($who)"
                }
            }
            close $fh
            ::datadir::commit $tmp $times_file
        } err]} {
            putlog "\[autorestrict\] warning: couldn't save the times to\
                $times_file: $err"
            catch { close $fh }
            catch { file delete -- $tmp }
            return 0
        }
        return 1
    }

    proc times_load {} {
        variable times_file
        variable file_minutes
        if {![file exists $times_file]} { return }
        if {[catch {
            if {[file type $times_file] ne "file" || [file size $times_file] > 4096} {
                error "not a small regular file"
            }
            set fh [open $times_file {RDONLY NONBLOCK}]
            set data [read $fh 4096]
            close $fh
        } err]} {
            catch { close $fh }
            putlog "\[autorestrict\] warning: couldn't read $times_file:\
                $err ([::datadir::keep_damaged $times_file])"
            return
        }
        set stale 0
        foreach line [split $data "\n"] {
            if {[string trim $line] eq ""} { continue }
            lassign [split $line "\t"] who n was
            set n [read_minutes $n]
            if {$who ni {trustedop other} || $n eq "" || $was ne $file_minutes($who)} {
                set stale 1
                continue
            }
            set_minutes $who $n
        }
        # Drop them for good, or they would come back once the file has its
        # old number again.
        if {$stale} { times_save }
    }

    #-------------------------------------------------------------------
    # Show or change the times. $by is who asked, $words what was typed
    # after the command, $cmd the command itself. Returns the answer. The
    # caller has checked that $by may change them.
    #-------------------------------------------------------------------
    proc time_command {by words cmd} {
        variable restrict_seconds
        variable long_restrict_seconds
        set usage "$cmd trustedop <minutes> or $cmd other <minutes>"
        if {![llength $words]} {
            return "+R lasts [help_minutes $long_restrict_seconds] after a ban by trustedop and [help_minutes $restrict_seconds] after any other ban. Bot masters can change it: $usage"
        }
        set who [string tolower [lindex $words 0]]
        set n   [read_minutes [lindex $words 1]]
        if {[llength $words] != 2 || $who ni {trustedop other} || $n eq ""} {
            return "Usage: $usage (whole minutes, 1 to 1440)"
        }
        if {$who eq "trustedop"} {
            set old  [expr {$long_restrict_seconds / 60}]
            set what "a ban by trustedop"
        } else {
            set old  [expr {$restrict_seconds / 60}]
            set what "any other ban"
        }
        if {$n == $old} { return "+R already lasts ${n}m after $what." }
        set_minutes $who $n
        putlog "\[autorestrict\] +R after $what changed from ${old}m to ${n}m\
            by [logsafe $by]"
        set txt "+R now lasts ${n}m after $what (was ${old}m). A +R that is already on keeps its time."
        if {![times_save]} {
            append txt " It could NOT be saved, so a rehash or restart undoes it; see the log."
        }
        return $txt
    }

    #-------------------------------------------------------------------
    # bind pub !restricttime
    #-------------------------------------------------------------------
    proc cmd_time {nick uhost hand chan text} {
        variable time_trigger
        variable time_flags
        set words [regexp -all -inline {\S+} $text]
        set may [expr {$time_flags ne "" && [matchattr $hand $time_flags]}]
        if {!$may && [help_ratelimited $uhost "(time)"]} { return }
        if {![channel_allowed $chan]} {
            help_send $nick $chan "This channel is not managed by the auto-restrict script."
            return
        }
        if {[llength $words] && !$may} {
            help_send $nick $chan "Only bot masters can change the times. $time_trigger alone shows them."
            return
        }
        help_send $nick $chan [time_command "$nick ($hand)" $words $time_trigger]
    }

    #=====================================================================
    # PUBLIC HELP COMMAND (!restricthelp)
    #
    # Everything below answers the in-channel !restricthelp trigger. It
    # reads restrict_seconds/restrict_channels/long_ban_masks directly --
    # no copy, no separate config -- so the help text can never drift out
    # of sync with what the rest of this script actually does.
    #=====================================================================

    proc help_id {host} {
        # Counted by host only: nick and ident can be changed for a new allowance.
        set host [string range $host 0 128]
        return [string tolower [string range $host [expr {[string last @ $host] + 1}] end]]
    }

    # Returns 1 (and does NOT record a hit) if the caller is still on
    # cooldown. Returns 0 and records this hit if they're clear to proceed.
    # Same shape as chan_has_mode above: read the two scope
    # flags once, test only the table(s) that scope actually uses, and
    # write only those same tables on a clear hit -- under "global" or
    # "percmd" alone, the unused table would otherwise fill with entries
    # nothing ever consults, burning memory until the sweep ages them out.
    proc help_ratelimited {host topic} {
        variable help_ratelimit_secs
        variable help_ratelimit_scope
        variable help_ratelimit_maxentries
        variable help_last_global
        variable help_last_percmd

        set now [unixtime]
        set id  [help_id $host]
        set key "$id,$topic"
        set blocked 0

        set use_global [expr {$help_ratelimit_scope eq "global" || $help_ratelimit_scope eq "both"}]
        set use_percmd [expr {$help_ratelimit_scope eq "percmd" || $help_ratelimit_scope eq "both"}]

        if {$use_global} {
            if {[info exists help_last_global($id)]
                    && ($now - $help_last_global($id)) < $help_ratelimit_secs} {
                set blocked 1
            }
        }
        if {!$blocked && $use_percmd} {
            if {[info exists help_last_percmd($key)]
                    && ($now - $help_last_percmd($key)) < $help_ratelimit_secs} {
                set blocked 1
            }
        }

        if {!$blocked} {
            if {$use_global} {
                if {[array size help_last_global] >= $help_ratelimit_maxentries} {
                    help_evict_oldest help_last_global
                }
                set help_last_global($id) $now
            }
            if {$use_percmd} {
                if {[array size help_last_percmd] >= $help_ratelimit_maxentries} {
                    help_evict_oldest help_last_percmd
                }
                set help_last_percmd($key) $now
            }
        }
        return $blocked
    }

    # Removes the single oldest (smallest-timestamp) entry from the named
    # cooldown array, so a fast burst of distinct callers can inflate
    # neither table past help_ratelimit_maxentries regardless of how
    # quickly it arrives -- the time-based sweep below only ages out
    # entries once they're already stale, which a burst of all-fresh
    # entries is by definition not yet. arrname is only ever set
    # internally, from help_ratelimited above, never from user input.
    proc help_evict_oldest {arrname} {
        upvar #0 ::autorestrict::$arrname arr
        set oldest_key ""
        set oldest_val 0
        foreach k [array names arr] {
            if {$oldest_key eq "" || $arr($k) < $oldest_val} {
                set oldest_key $k
                set oldest_val $arr($k)
            }
        }
        if {$oldest_key ne ""} { unset arr($oldest_key) }
    }

    # Text bound for the channel/query, as opposed to logsafe (which is
    # for a short fragment embedded in a log line). Same control-byte
    # strip, longer cap.
    proc pub_safe {s} {
        regsub -all {[\r\n\001]} $s "" s
        return [string range $s 0 400]
    }

    # A PRIVMSG/NOTICE target, which has stricter rules than message text:
    # text may contain spaces, a target may not. pub_safe alone is not
    # enough here -- it strips control bytes but leaves spaces, and a
    # space in the target would split "$verb $target :$text" into a
    # different IRC command than intended rather than merely looking odd.
    # Take the first whitespace-delimited word and drop a leading ":" (which
    # would otherwise start the trailing parameter early).
    proc pub_target {s} {
        regsub -all {[\r\n\001]} $s "" s
        set s [lindex [split [string trim $s]] 0]
        if {[string index $s 0] eq ":"} { set s [string range $s 1 end] }
        return [string range $s 0 63]
    }

    proc help_send {nick chan text} {
        variable help_output
        set text [pub_safe $text]

        switch -- $help_output {
            channel { set target $chan; set verb PRIVMSG }
            msg     { set target $nick; set verb PRIVMSG }
            notice  { set target $nick; set verb NOTICE  }
            default { set target $nick; set verb NOTICE  }
        }
        # The target is sanitized too, not just the text -- see pub_target
        # for why it needs stricter treatment than the message body. The
        # server should never relay a nick that needs this, which is
        # exactly the assumption logsafe above also refuses to rely on.
        set target [pub_target $target]
        if {$target eq ""} {
            set target [pub_target $nick]
            set verb   NOTICE
        }
        if {$target eq "" || $text eq ""} { return }

        # puthelp: the full index is eight lines, and on putserv a few
        # !restricthelp users could hold up the bot's own mode/kick traffic.
        puthelp "$verb $target :$text"
    }

    proc help_minutes {secs} {
        if {![string is integer -strict $secs] || $secs <= 0} { return "an unknown amount of time" }
        set m [expr {$secs / 60}]
        if {$m < 1} { set m 1 }
        return "${m}m"
    }

    # Builds the topic list fresh on every call, straight from the live
    # config variables -- see the section banner above.
    proc help_menu {} {
        variable restrict_seconds
        variable long_restrict_seconds
        variable long_ban_masks
        variable restrict_channels
        variable time_trigger

        set restrict_txt [help_minutes $restrict_seconds]
        # Public text: the nick is enough, leave the host out.
        if {[llength $long_ban_masks]} {
            set long_txt [help_minutes $long_restrict_seconds]
            set time_txt "$long_txt after a ban by trustedop, $restrict_txt after any other ban"
            set more_txt ""
            if {$long_restrict_seconds > $restrict_seconds} {
                set more_txt " A ban by trustedop lengthens a shorter time to $long_txt."
            }
        } else {
            set time_txt "$restrict_txt after a ban"
            set more_txt ""
        }

        if {[llength $restrict_channels]} {
            set chan_txt [join $restrict_channels ", "]
        } else {
            set chan_txt "every channel the bot is on"
        }

        return [list \
            [list overview  "This channel goes \x02+R\x02 (registered users only) when a ban is set, then reverts to normal on its own: $time_txt. It is automatic and temporary -- nobody has to remember to undo it."] \
            [list trigger   "Only a ban makes the bot set +R. Kicks do not. For a +R that was set by hand see \x02manual\x02."] \
            [list time      "+R lasts $time_txt. If +R is already on, it is not set twice, and the time that is left is not cut short or restarted.$more_txt"] \
            [list commands  "\x02$time_trigger\x02 shows both times. Bot masters can change them: \x02$time_trigger trustedop <minutes>\x02 for bans by trustedop, \x02$time_trigger other <minutes>\x02 for any other ban (1 to 1440). It works from the next ban on and is kept after a restart."] \
            [list scope     "Managed here: $chan_txt."] \
            [list manual    "Ops can lift or reconfigure this on the bot's partyline with \x02.autorestrict\x02 (status/time/off/clear -- master flag). A +R set by hand is timed as well ($restrict_txt). To keep it on, set it and then use \x02.autorestrict clear <channel>\x02; the next ban starts a countdown again."] \
        ]
    }

    proc help_footer {} {
        return "This is background automation, not a moderation action against you personally -- ask a channel op if you have questions about a ban."
    }

    proc cmd_help {nick host hand chan arg} {
        variable help_trigger

        set sub [string tolower [string trim $arg]]
        set menu [help_menu]

        # The cooldown bucket has to be resolved BEFORE rate limiting,
        # because it is part of the percmd key.
        #
        # Two bugs fixed here at once:
        #
        #  a) this used to pass $help_trigger, a CONSTANT, as the "topic".
        #     Every call from one user produced the identical key and
        #     help_last_percmd became a byte-for-byte duplicate of
        #     help_last_global -- twice the memory for zero extra
        #     throttling -- while the variable's own comment advertised
        #     the key as "id,topic". Under scope "percmd" it also meant
        #     the per-topic limit did not exist.
        #
        #  b) keying on the raw argument instead would be worse: $arg is
        #     attacker-controlled and unbounded, so "!restricthelp <4kb of
        #     junk>", repeated with different junk, would mint an unlimited
        #     number of distinct keys, each one a 4kb array key. help_id
        #     already caps nick and host for precisely this reason.
        #     Anything that is not a real topic collapses into one shared
        #     bucket, so a user's key count is bounded by the topic list
        #     rather than by what they can type.
        set valid 0
        foreach entry $menu {
            if {$sub eq [lindex $entry 0]} { set valid 1 ; break }
        }
        if {$sub eq ""} {
            set bucket "(index)"
        } elseif {$valid} {
            set bucket $sub
        } else {
            set bucket "(unknown)"
        }

        # Rate limiting comes before ANY reply path below, including the
        # not-managed-here one. Gating the channel check ahead of it would
        # leave that reply unthrottled, which is a flood vector: the bot
        # sits in channels this script does not manage, and anyone there
        # could hold down the trigger for an unlimited stream of replies.
        if {[help_ratelimited $host $bucket]} { return }

        # Every other bind in this script gates on channel_allowed; this
        # one was the exception. Without it the command answered in EVERY
        # channel the bot sits in, and confidently told people in channels
        # this script does not manage that "this channel goes +R after a
        # ban", naming a managed scope that is some other channel
        # entirely -- advice that is simply false where it was being read.
        # Answer honestly rather than either lying or ignoring them.
        if {![channel_allowed $chan]} {
            help_send $nick $chan "This channel is not managed by the\
                auto-restrict script -- nothing here sets it +R\
                automatically, so $help_trigger has nothing to explain\
                about this channel."
            return
        }

        if {$sub eq ""} {
            help_send $nick $chan "Why is this channel +R? Topics -- use \"$help_trigger <topic>\" for one, or read on for all of them:"
            foreach entry $menu {
                lassign $entry topic desc
                help_send $nick $chan "\x02$topic\x02 -- $desc"
            }
            help_send $nick $chan [help_footer]
            return
        }

        foreach entry $menu {
            lassign $entry topic desc
            if {$sub eq $topic} {
                help_send $nick $chan "\x02$topic\x02 -- $desc"
                return
            }
        }

        set topics {}
        foreach entry $menu { lappend topics [lindex $entry 0] }
        help_send $nick $chan "No such topic \"[pub_safe $sub]\". Topics: $topics"
    }

    # Arms/re-arms the stale-cooldown-entry sweep for the help ratelimit
    # tables. No dedup logic needed here the way schedule_cleanup patterns
    # elsewhere need it: this proc's own name starts with
    # ::autorestrict::, so the generic "sweep every ::autorestrict::*
    # utimer by command name" loop at the top of this file already kills
    # any pending one before this is ever called again on a rehash.
    proc help_schedule_cleanup {} {
        variable help_ratelimit_cleanup_secs
        catch { utimer $help_ratelimit_cleanup_secs ::autorestrict::help_cleanup }
    }

    proc help_cleanup {} {
        # Re-armed FIRST: it used to be the last line, so one error in the
        # sweep below ended the periodic cleanup until the next restart.
        help_schedule_cleanup
        variable help_last_global
        variable help_last_percmd
        variable help_ratelimit_secs

        set keep 7200
        if {($help_ratelimit_secs * 2) > $keep} { set keep [expr {$help_ratelimit_secs * 2}] }
        set cutoff [expr {[unixtime] - $keep}]

        foreach key [array names help_last_global] {
            if {$help_last_global($key) < $cutoff} { unset help_last_global($key) }
        }
        foreach key [array names help_last_percmd] {
            if {$help_last_percmd($key) < $cutoff} { unset help_last_percmd($key) }
        }

    }

    #-------------------------------------------------------------------
    # .autorestrict -- partyline status/control (master 'm' flag).
    #
    # There was no command at all before this: an op wondering why a
    # channel was +R had only the log. Added .autorestrict (master flag)
    # with status/off/clear subcommands.
    #
    #   .autorestrict              status of every tracked channel
    #   .autorestrict status       same
    #   .autorestrict time [trustedop|other <minutes>]  show or change the times
    #   .autorestrict off <chan>   lift +R now (only a +R this script is timing)
    #   .autorestrict clear <chan> stop tracking, leave the mode alone
    #   .autorestrict help         this list
    #-------------------------------------------------------------------
    proc dcc_usage {idx} {
        variable restrict_seconds
        variable long_restrict_seconds
        variable long_ban_masks
        variable help_trigger
        putdcc $idx "\002.autorestrict\002 -- +R when a ban is set, lifted\
            after [expr {$restrict_seconds / 60}]m. Nothing else sets +R. A +R\
            set by hand is timed and lifted too."
        putdcc $idx "  .autorestrict \[status\]      -- what is tracked right now"
        putdcc $idx "  .autorestrict time         -- show both times"
        putdcc $idx "  .autorestrict time trustedop <minutes>  -- after a ban by trustedop"
        putdcc $idx "  .autorestrict time other <minutes> -- after any other ban"
        putdcc $idx "  .autorestrict off <chan>   -- -R now; tracked until the server confirms it"
        putdcc $idx "  .autorestrict clear <chan> -- forget the channel, leave its mode alone"
        if {[llength $long_ban_masks]} {
            putdcc $idx "  A ban by [join $long_ban_masks {, }] gives\
                [expr {$long_restrict_seconds / 60}]m."
        }
        putdcc $idx "  A running countdown is not restarted or cut short by\
            another ban; a ban with a longer time lengthens it."
        putdcc $idx "  To keep a +R that you set by hand: set it, then use\
            .autorestrict clear <chan>. (After the next ban, or when the bot\
            rejoins the channel, it is timed again.)"
        putdcc $idx "  Channel users can ask \x02$help_trigger\x02 for the same info in-channel."
    }

    proc dcc_cmd {hand idx text} {
        variable state
        variable restrict_channels
        variable restrict_seconds
        variable long_restrict_seconds
        variable long_ban_masks
        variable retry_seconds
        set args [regexp -all -inline {\S+} $text]
        set sub  [string tolower [lindex $args 0]]
        set chan [lindex $args 1]

        switch -- $sub {
            "" - "status" {
                if {[llength $restrict_channels]} {
                    putdcc $idx "autorestrict: managing [join $restrict_channels {, }]"
                } else {
                    putdcc $idx "autorestrict: managing every channel the bot is on"
                }
                if {[llength $long_ban_masks]} {
                    putdcc $idx "  a ban by [join $long_ban_masks {, }]:\
                        [expr {$long_restrict_seconds / 60}]m"
                }
                putdcc $idx "  any other ban: [expr {$restrict_seconds / 60}]m"
                set now [unixtime]
                set any 0
                foreach c [lsort [array names state]] {
                    lassign $state($c) ch owned deadline retries started
                    set any 1
                    set mode [chan_has_mode $ch R]
                    if {$mode == 1} {
                        set modetxt "+R"
                    } elseif {$mode == 0} {
                        set modetxt "not +R"
                    } else {
                        set modetxt "mode unknown"
                    }
                    set left [expr {($deadline - $now) / 60}]
                    if {$left < 0} { set left 0 }
                    set note ""
                    if {$retries > 0} { set note " (retrying, $retries so far)" }
                    putdcc $idx [format "  %-20s timed, %s, due off in %dm%s" \
                        $ch $modetxt $left $note]
                }
                if {!$any} { putdcc $idx "  nothing tracked." }
            }
            "time" {
                putdcc $idx [time_command $hand [lrange $args 1 end] ".autorestrict time"]
            }
            "off" {
                if {$chan eq "" || ![validchan $chan]} {
                    putdcc $idx "Usage: .autorestrict off <channel>"
                    return 1
                }
                if {![st_owned $chan]} {
                    putdcc $idx "Not tracking a +R on $chan -- refusing.\
                        Use .mode $chan -R by hand if you want it off."
                    return 1
                }
                # Due now, and tracked until the server confirms the -R: a
                # queued MODE line proves nothing. on_mode_restrict_off
                # clears the record; until then expire keeps trying.
                set now [unixtime]
                st_put $chan 1 $now 0 [lindex [st_get $chan] 4]
                arm_timer $chan [expr {$now + $retry_seconds}]
                putlog "\[autorestrict\] -R on $chan forced by $hand"
                if {![botisop $chan]} {
                    putdcc $idx "The bot has no op on $chan. It keeps trying every $retry_seconds seconds."
                } elseif {[set err [push_lift $chan]] ne ""} {
                    putdcc $idx "pushmode -R failed on $chan: $err. It is tried again in $retry_seconds seconds."
                } else {
                    putdcc $idx "-R sent for $chan; tracked until the server confirms it."
                }
            }
            "clear" {
                if {$chan eq ""} {
                    putdcc $idx "Usage: .autorestrict clear <channel>"
                    return 1
                }
                take_held [casefold $chan]
                cancel_timer $chan
                st_clear $chan
                putlog "\[autorestrict\] tracking for [logsafe $chan] cleared by $hand\
                    (channel mode left as-is)"
                putdcc $idx "Cleared tracking for $chan. Its mode was not changed."
            }
            default { dcc_usage $idx }
        }
        return 1
    }

    # Binds. Each registration is recorded in ::autorestrict::bound and it
    # is that record -- not the literal values written here -- that gets
    # unbound on the next load. Unbinding by literal is a guaranteed no-op
    # the moment a mask or flag is edited, which would leave the old bind
    # live alongside the new one: every event firing twice, two
    # independent -R countdowns, and the first utimer id leaked. It is also
    # what drops the kick/pubm/notc binds of the revision before item 39.
    variable bound
    if {![info exists bound]} { set bound {} }
    proc unbind_all {} {
        variable bound
        foreach b $bound { catch { unbind {*}$b } }
        set bound {}
    }
    unbind_all

    # Precise masks: the old "bind mode - *" invoked the proc for every
    # mode change on every channel and then discarded almost all of them.
    #
    # The pub bind uses $help_flags/$help_trigger (config, not literal)
    # the same way masterhelp.tcl binds its own !bhelp -- unlike the fixed
    # binds above, this one's trigger/flags are meant to be edited, so it
    # has to be looked up here, not hardcoded. The generic bound-tracking
    # loop above already handles unbinding whatever this resolved to on
    # the PREVIOUS load, so a rehash that edits either one still can't
    # leave a stale bind behind.
    proc bind_all {} {
        variable bound
        variable time_trigger
        variable help_flags
        variable help_trigger
        foreach b [list \
            [list mode - "* +b"   ::autorestrict::on_mode_ban] \
            [list mode - "* +R"   ::autorestrict::on_mode_restrict_on] \
            [list mode - "* -R"   ::autorestrict::on_mode_restrict_off] \
            [list join - *        ::autorestrict::on_join] \
            [list dcc  m autorestrict ::autorestrict::dcc_cmd] \
            [list pub  -|- $time_trigger ::autorestrict::cmd_time] \
            [list pub  $help_flags $help_trigger ::autorestrict::cmd_help]] {
            if {[catch { bind {*}$b } err]} {
                putlog "\[autorestrict\] failed to bind [lindex $b 0]\
                    [lindex $b 2]: $err"
            } else {
                lappend bound $b
            }
        }
    }
    bind_all

    # $fresh: a real start of the bot, not a .rehash (see need_state_load).
    proc start {fresh} {
        # The times set by command first: everything below uses them.
        if {[catch { times_load } err]} {
            putlog "\[autorestrict\] the saved times were not loaded: $err"
        }
        if {$fresh} {
            if {[catch { st_load } err]} {
                putlog "\[autorestrict\] the saved locks were not loaded: $err"
            }
            # At a start Eggdrop reads its channel file after the scripts,
            # so no channel is known yet and every saved lock would be
            # dropped as belonging to a removed channel. Look again once the
            # bot is up.
            utimer 10 [list ::autorestrict::resync_all]
        } else {
            # Re-arm countdowns preserved across this reload.
            resync_all
            # So is a +R that was waiting (item 41); kill_timers took its timer.
            variable held
            foreach {c v} [array get held] {
                unset held($c)
                trigger {*}[lrange $v 0 2]
            }
        }
        # The !restricthelp cooldown sweep; kill_timers removed the old one.
        help_schedule_cleanup
    }
    start $need_state_load
}

putlog "restrict.tcl is loaded"
