# Decoy activity and held Get: hand projections of Rust, Swift and Blood decisions

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Scalar functions emitted by `stage.py`. For visibility and the locked box the Rust and the Blood projection are one text, emitted for both after the stager's own check of the kind lists. `copies` has a condition cut from each source; the return path and all Swift sides are written by hand. Several Blood held-Get functions contain expressions cut from the UI sources with flags substituted. Ten files are pinned by SHA-256.
- **Shows:** The four exchange pairs return equal values. For held Get the two projections agree on the route, and differ on the feed when an entry is shown and deleted, and on Recent for a hit that is not shared.
- **Assumes:** That each projection says what its program does; membership, copy recognition, host match and name folding are shared inputs. The history theorem takes two runs that both obey the Blood step rule with the same inputs: it compares Blood with Blood, and its conclusion is that rule for one step.
- **Does not show:** That nothing of the real vault reaches the decoy's display, that Swift and Blood show the same results, or that a late answer from an earlier session is refused.
<!-- scope:end -->

[Staging](stage.py) reads the original Vulti Git objects at
`3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`, checks the vault and actlog
harness pins, checks [full source hashes](sources.sha256) on both sides,
and checks ordered fragments before building scalar Blood projections.
The pCIC checker verifies those projections. Source extraction, translation
and the mapping from application values to scalar inputs require review.

## Exchange of activity between sessions

Four comparison contracts agree for all inputs. Each calls projections
of Rust activity.rs and Blood activity.blood, with one postcondition used for both sides. For visibility and the locked box the two projections are the same text; for the return path both are written by hand.
The stager extracts the kind lists from both sources and checks their
string constants. Staging checks the two exact lists before grouping
kinds by action for each predicate. The kernel sees the grouped codes.
For visibility, 1 denotes unconditional visibility and 2 denotes testing
site membership. For the locked box, 1 denotes a listed kind. Other codes
follow the respective default case. The grouping and string classification
are trusted. The boxed comparison checks the reduced flag alone.

* Visibility permits unlock, device added, Get none, Get refused and rename,
  permits Get and fill on a host
  or folded-name match, and excludes other kinds.
* The locked box kinds are Get, Get none, Get refused, fill, add, edit and
  device added.
* A real event contributes its payload to the desired decoy copies only
  if it lacks the decoy mark, its ID is absent in that decoy, and the
  visibility test permits it. A zero result here denotes no contribution
  or a zero-valued observation.
* The return path marks a native decoy event for the real log only if it
  is neither a copy, already present there, nor a locked box event.

The two local composition checks reject an unrecognized Get or fill
even for arbitrary payloads, and exclude a marked return event from
being sent back as a new copy. These cover the desired-event decision,
before grouping, truncating, sealing or persisting records. They assume
the same ID membership, copy recognition, host matching and name
normalization results. They do not assert that all information in an
allowed event is harmless or that an older copy is erased.

## Held Get and changes of screen or session

The Swift comparison covers three decisions; the Swift side of each is written by hand in stage.py after substring checks on QuickTier and AppModel.

* Both paths select the decoy lookup for held Get and normal lookup for
  ordinary Get. Shared logins are deliberately included. Blood reads both
  private files first and discards those two reads. This proof concerns
  which lookup result is selected.
* At the input to rebuilding the decoy store, Blood additionally filters
  deleted entries. The selection differs exactly for a deleted entry whose
  ID is shown, if supplied at this stage.
* Swift clears every Recent flag on held Get. Blood clears the shared flags
  and passes through the private flag. These differ exactly for a private
  hit carrying a Recent bit. Blood normally writes the decoy store with
  an empty Recent list. Neither difference proves a reachable discrepancy.

The Blood proof uses extracted branches of decoy_of, the Get job,
at_locked_home, gets and got_it. The model uses nonzero flags and u64
observations of a result, including the ordinary result after recent-use
ranking. The delivery step keeps the old observation on a missing result,
an open vault, a screen other than Locked, absence of both main and
member access, or a changed trimmed query. Otherwise held Get delivers the
companion plus shared result and bypasses ordinary ranking.

The held_private composition starts with a particular non-shared row
absent from the previous display. If the row is deleted or its ID is
absent from the shown set, a held completion cannot display that row,
even for arbitrary candidate matches and rankings. This assumes a
freshly rebuilt store, no duplicate identity or shared copy of the row,
and a lookup that returns no hit for a row absent from the index.

[Induction](held.proof) takes two runs that both obey the Blood held_step rule with the same flags and companion result, and shows equality at every finite prefix of
held completion steps starting from equal displays, even when ordinary
results and rankings differ arbitrarily between runs. Availability,
companion and shared results, sites, current access, screen and open status
can change at every step but are shared between runs. This is a property
of those completion steps. Other UI actions, errors outside the callback,
authorization, timing, disk effects, store construction and lookup internals
are outside the theorem. Returning to the same locked home with the same
site satisfies the callback guard even after an intervening session change.
The guard does not compare session generations. Scheduling and cancellation
determine whether such an answer can arrive.

## Reproduction

Run `./run.sh PRODUCER VULTI_BLOOD` with the producer, strict rechecker
and the Rust checkout available at `$VULTI_RUST` (default
`$HOME/Dev/Vulti/vulti`). Append `--replay` to check only the saved
bundles against the named headlines and receipts, without reading sources.
