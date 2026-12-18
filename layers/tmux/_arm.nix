# Pure helper: arm delay in ms -> exact decimal seconds string for run-shell -d.
# 1000 -> "1", 1500 -> "1.500", 250 -> "0.250". Never integer-truncates.
{ lib }:
{
  seconds = ms:
    assert ms > 0;
    let
      s = ms / 1000;
      r = ms - s * 1000;
      pad = if r < 10 then "00" else if r < 100 then "0" else "";
    in
    if r == 0 then toString s else "${toString s}.${pad}${toString r}";
}
