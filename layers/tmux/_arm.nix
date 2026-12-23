# Pure helper: arm delay in ms -> exact decimal seconds string for run-shell -d.
# 1000 -> "1", 1500 -> "1.500", 250 -> "0.250". Never integer-truncates.
{ lib }:
rec {
  seconds = ms:
    assert ms > 0;
    let
      s = ms / 1000;
      r = ms - s * 1000;
      pad = if r < 10 then "00" else if r < 100 then "0" else "";
    in
    if r == 0 then toString s else "${toString s}.${pad}${toString r}";

  # Server-global arm generation counter. Every arm stores a fresh value of it.
  seq = "@hyprmux-arm-seq";

  # set <opt> <ms> -> the tmux commands that arm <opt> and schedule its expiry.
  # A scheduled run-shell cannot be cancelled, so the expiry is TOKEN-GUARDED
  # (04-REVIEW WR-02): the arm value is a fresh generation number, captured
  # into the delayed job when it is scheduled (#{opt} is expanded then; ##{..}
  # survives as #{..} and is compared when the job fires). A stale job from an
  # earlier arm of the same option sees a different value and clears nothing,
  # so arm -> disarm -> re-arm inside one armMs keeps the new arm alive for its
  # full window. The value is always >= 1, so `if -F '#{opt}'` stays truthy.
  set = opt: ms: [
    "set -gF ${seq} '#{e|+:#{${seq}},1}'"
    "set -gF ${opt} '#{${seq}}'"
    "run-shell -b -d ${seconds ms} 'tmux if -F \"##{==:##{${opt}},#{${opt}}}\" \"set -gqu ${opt}\" 2>/dev/null'"
  ];
}
