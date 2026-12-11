# Writes the line chart of the README from `snapshots/AppendGasCurve.json`: the mean gas of the appends of 1 leaf against
# the leaf count, for the hash `$hash`: `jq -r --arg hash poseidon2 -f line-chart.jq AppendGasCurve.json`. The README
# gives its title.

def commas: tostring | if length <= 3 then . else (.[:-3] | commas) + "," + .[-3:] end;

def short:
  if . == 0 then "0"
  elif . >= 1000000 then (. / 100000 | round | . / 10 | tostring) + "M"
  else (. / 1000 | round | commas) + "k" end;

def superscript:
  tostring | split("") | map({"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"}[.]) | join("");

# The smallest of 1, 2, 2.5, 3 and 5 times a power of ten that splits `$largest` into at most 4 steps.
def tickStep($largest):
  ($largest / 4) as $raw
  | pow(10; $raw | log10 | floor) as $magnitude
  | [1, 2, 2.5, 3, 5, 10][] | . * $magnitude | select(. >= $raw);

. as $gas
| [4, 8, 12, 16, 20, 24] as $exponents
| 72 as $left | 480 as $right | 96 as $top | 336 as $bottom
| [
    {key: "belt-1", class: "belt", name: "Merkle Mountain Belt"},
    {key: "growing-depth", class: "growing", name: "Growing-depth Merkle tree"},
    {key: "fixed-depth-24", class: "other", label: "depth 24"},
    {key: "fixed-depth-16", class: "other", label: "depth 16"},
    {key: "fixed-depth-8", class: "other", label: "depth 8"}
  ] as $series
# The mean gas of the appends of 1 leaf at each leaf count of the curve, with the exponent of the leaf count.
| [
    $series[]
    | . as $tree
    | . + {points: [
        $gas | to_entries[]
        | (.key | capture("^\($hash)/\($tree.key)/(?<count>[0-9]+)$")) as $match
        | {exponent: ($match.count | tonumber | log2), gas: (.value | tonumber)}
      ] | sort_by(.exponent)}
  ] as $lines
| ([$lines[].points[].gas] | max) as $largestGas
| ([tickStep($largestGas)] | first) as $step
| ($largestGas / $step | ceil | . * $step) as $axisTop
| def x($exponent): ($left + ($exponent - $exponents[0]) / ($exponents[-1] - $exponents[0]) * ($right - $left)) * 10 | round / 10;
  def y($gas): ($bottom - $gas / $axisTop * ($bottom - $top)) * 10 | round / 10;
  "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 46 720 346\" width=\"720\" font-family=\"-apple-system, BlinkMacSystemFont, Segoe UI, Helvetica, Arial, sans-serif\" font-size=\"13\">",
  "<style>",
  ".bg{fill:#ffffff}.text{fill:#1f2328}.muted{fill:#59636e}.grid{stroke:#d1d9e0}",
  ".belt{stroke:#0969da}.growing{stroke:#bc4c00}.other{stroke:#8c959f}",
  ".dot-belt{fill:#0969da}.dot-growing{fill:#bc4c00}.dot-other{fill:#8c959f}.dot-belt,.dot-growing,.dot-other{stroke:#ffffff}",
  ".value{font-variant-numeric:tabular-nums}",
  "@media (prefers-color-scheme: dark){",
  ".bg{fill:#0d1117}.text{fill:#e6edf3}.muted{fill:#9198a1}.grid{stroke:#3d444d}",
  ".belt{stroke:#4493f8}.growing{stroke:#db6d28}.other{stroke:#656c76}",
  ".dot-belt{fill:#4493f8}.dot-growing{fill:#db6d28}.dot-other{fill:#656c76}.dot-belt,.dot-growing,.dot-other{stroke:#0d1117}}",
  "</style>",
  "<rect class=\"bg\" y=\"46\" width=\"720\" height=\"346\" rx=\"8\"/>",
  (
    [{class: "belt", label: "Merkle Mountain Belt, typical append size 1", x: 16}, {class: "growing", label: "Growing-depth Merkle tree", x: 330}, {class: "other", label: "Fixed-depth Merkle tree", x: 530}]
    | .[]
    | "<line class=\"\(.class)\" x1=\"\(.x)\" y1=\"68\" x2=\"\(.x + 20)\" y2=\"68\" stroke-width=\"2\"/>",
      "<text class=\"muted\" x=\"\(.x + 26)\" y=\"72\" font-size=\"12\">\(.label)</text>"
  ),
  (
    range(0; $axisTop + 1; $step) as $tick
    | "<line class=\"grid\" x1=\"\($left)\" y1=\"\(y($tick))\" x2=\"\($right)\" y2=\"\(y($tick))\" stroke-width=\"1\"/>",
      "<text class=\"muted value\" x=\"\($left - 8)\" y=\"\(y($tick) + 4)\" font-size=\"12\" text-anchor=\"end\">\($tick | short)</text>"
  ),
  (
    $exponents[]
    | "<text class=\"muted\" x=\"\(x(.))\" y=\"\($bottom + 20)\" font-size=\"12\" text-anchor=\"middle\">2\(superscript)</text>"
  ),
  "<text class=\"muted\" x=\"\(($left + $right) / 2)\" y=\"\($bottom + 42)\" font-size=\"12\" text-anchor=\"middle\">Leaves before the appends</text>",
  (
    $lines[]
    | . as $line
    | "<polyline class=\"\(.class)\" fill=\"none\" stroke-width=\"2\" stroke-linejoin=\"round\" points=\"\([.points[] | "\(x(.exponent)),\(y(.gas))"] | join(" "))\"/>",
      (.points[-1] | "<circle class=\"dot-\($line.class)\" cx=\"\(x(.exponent))\" cy=\"\(y(.gas))\" r=\"4\" stroke-width=\"2\"/>")
  ),
  (
    $lines[]
    | select(.label)
    | .points[-1] as $last
    # The highest point under the label, which is about 52 pixels wide.
    | ([.points[] | select(x(.exponent) >= x($last.exponent) - 52) | .gas] | max) as $peak
    | "<text class=\"muted value\" x=\"\(x($last.exponent))\" y=\"\(y($peak) - 9)\" font-size=\"12\" text-anchor=\"end\">\(.label)</text>"
  ),
  # The end values of the belt and the growing-depth tree, at least 15 pixels apart.
  (
    [$lines[] | select(.label | not) | {name, y: y(.points[-1].gas), gas: .points[-1].gas}]
    | sort_by(.y)
    | reduce .[] as $value ([]; . + [$value + {y: ([$value.y, ((.[-1].y // -100) + 15)] | max)}])
    | .[]
    | "<text class=\"text value\" x=\"\($right + 10)\" y=\"\(.y + 4)\" font-size=\"12\">\(.name) \(.gas | short)</text>"
  ),
  "</svg>"
