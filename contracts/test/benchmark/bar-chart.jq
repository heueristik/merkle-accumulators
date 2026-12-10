# Writes the bar chart of the README from `snapshots/AppendGasBenchmark.json`, for the hash `$hash`:
# `jq -r --arg hash poseidon2 -f bar-chart.jq AppendGasBenchmark.json`. The README gives its title.

def commas: tostring | if length <= 3 then . else (.[:-3] | commas) + "," + .[-3:] end;

def kilo: (. / 1000 | round | commas) + "k";

# A bar with a square start at the baseline and a rounded end.
def bar($x; $y; $width; $class):
  "<path class=\"\($class)\" d=\"M\($x),\($y)h\($width - 4)a4,4 0 0 1 4,4v6a4,4 0 0 1 -4,4h-\($width - 4)z\"/>";

. as $gas
| 304 as $barX | 322 as $barWidth | 24 as $rowPitch | 134 as $groupPitch | 102 as $firstHeaderY
| [
    {key: "belt-1", label: "Merkle Mountain Belt, typical append size 1", class: "belt", showsMax: true},
    {key: "belt-4", label: "Merkle Mountain Belt, typical append size 4", class: "belt", showsMax: true},
    {key: "growing-depth", label: "Growing-depth Merkle tree", class: "growing", showsMax: true},
    {key: "fixed-depth-32", label: "Fixed-depth Merkle tree, depth 32", class: "other", showsMax: false}
  ] as $trees
| [
    {size: 1, title: "Appends of 1 leaf"},
    {size: 4, title: "Appends of 4 leaves"}
  ] as $groups
# The gas per leaf of each group and tree: the mean, and the maximum for the accumulators of this repository.
| [
    $groups[] as $group
    | $trees[] as $tree
    | "\($hash)/\($tree.key)/append-\($group.size)/2^20" as $workload
    | {
        mean: (($gas["\($workload)/mean"] | tonumber) / $group.size),
        max: (if $tree.showsMax then ($gas["\($workload)/max"] | tonumber) / $group.size else null end)
      }
  ] as $values
| ([$values[] | .mean, .max | values] | max) as $largestValue
| ($firstHeaderY + $groupPitch + 12 + ($trees | length) * $rowPitch + 16) as $height
| "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 46 720 \($height - 46)\" width=\"720\" font-family=\"-apple-system, BlinkMacSystemFont, Segoe UI, Helvetica, Arial, sans-serif\" font-size=\"13\">",
  "<style>",
  ".bg{fill:#ffffff}.text{fill:#1f2328}.muted{fill:#59636e}.belt{fill:#0969da}.belt-max{fill:#a8cbf3}.growing{fill:#bc4c00}.growing-max{fill:#f2c6a7}.other{fill:#8c959f}.axis{stroke:#d1d9e0}",
  ".value{font-variant-numeric:tabular-nums}",
  "@media (prefers-color-scheme: dark){",
  ".bg{fill:#0d1117}.text{fill:#e6edf3}.muted{fill:#9198a1}.belt{fill:#4493f8}.belt-max{fill:#24456f}.growing{fill:#db6d28}.growing-max{fill:#5a2d10}.other{fill:#656c76}.axis{stroke:#3d444d}}",
  "</style>",
  "<rect class=\"bg\" y=\"46\" width=\"720\" height=\"\($height - 46)\" rx=\"8\"/>",
  "<rect class=\"belt\" x=\"16\" y=\"62\" width=\"12\" height=\"12\" rx=\"2\"/>",
  "<rect class=\"growing\" x=\"30\" y=\"62\" width=\"12\" height=\"12\" rx=\"2\"/>",
  "<rect class=\"other\" x=\"44\" y=\"62\" width=\"12\" height=\"12\" rx=\"2\"/>",
  "<text class=\"muted\" x=\"62\" y=\"72\" font-size=\"12\">mean</text>",
  "<rect class=\"belt-max\" x=\"110\" y=\"62\" width=\"12\" height=\"12\" rx=\"2\"/>",
  "<rect class=\"growing-max\" x=\"124\" y=\"62\" width=\"12\" height=\"12\" rx=\"2\"/>",
  "<text class=\"muted\" x=\"142\" y=\"72\" font-size=\"12\">maximum</text>",
  (
    range($groups | length) as $g
    | ($firstHeaderY + $g * $groupPitch) as $headerY
    | "<text class=\"text\" x=\"16\" y=\"\($headerY)\" font-weight=\"600\">\($groups[$g].title)</text>",
      "<line class=\"axis\" x1=\"\($barX)\" y1=\"\($headerY + 8)\" x2=\"\($barX)\" y2=\"\($headerY + 12 + ($trees | length) * $rowPitch - 6)\" stroke-width=\"1\"/>",
      (
        range($trees | length) as $t
        | ($headerY + 12 + $t * $rowPitch) as $y
        | $values[$g * ($trees | length) + $t] as $value
        | ($value.mean / $largestValue * $barWidth | round) as $meanWidth
        | ($value.max // $value.mean | . / $largestValue * $barWidth | round) as $outerWidth
        | "<text class=\"text\" x=\"16\" y=\"\($y + 11)\">\($trees[$t].label)</text>",
          (if $value.max then bar($barX; $y; $outerWidth; "\($trees[$t].class)-max") else empty end),
          bar($barX; $y; $meanWidth; $trees[$t].class),
          "<text class=\"text value\" x=\"\($barX + $outerWidth + 8)\" y=\"\($y + 11)\" font-size=\"12\">\($value.mean | kilo)\(if $value.max then " (max \($value.max | kilo))" else "" end)</text>"
      )
  ),
  "</svg>"
