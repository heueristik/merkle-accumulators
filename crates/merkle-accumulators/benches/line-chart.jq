# Writes a line chart of the README from the criterion estimates: the time of `$operation` against the leaf count, for
# both accumulators: `jq -n -r --arg operation root -f line-chart.jq target/criterion/*/*/*/new/estimates.json`. The
# README gives its title.

def superscript:
  tostring | split("") | map({"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"}[.]) | join("");

# A time in microseconds, with one decimal below 10.
def microseconds:
  if . < 10 then (. * 10 | round) as $tenths | "\($tenths / 10 | floor).\($tenths % 10)" else round | tostring end
  | . + " µs";

# The smallest of 1, 2, 2.5 and 5 times a power of ten that splits `$largest` into at most 4 steps.
def tickStep($largest):
  ($largest / 4) as $raw
  | pow(10; $raw | log10 | floor) as $magnitude
  | [1, 2, 2.5, 5, 10][] | . * $magnitude | select(. >= $raw);

# Each estimate is at target/criterion/<accumulator>/<operation>/2_<exponent>/new/estimates.json.
[
  inputs
  | (input_filename | split("/")) as $path
  | {accumulator: $path[-5], operation: $path[-4], parameter: $path[-3], time: ((.slope // .mean).point_estimate / 1000)}
] as $estimates
| [4, 8, 12, 16, 20, 24] as $exponents
| 72 as $left | 480 as $right | 96 as $top | 336 as $bottom
| [
    {key: "merkle-mountain-belt", class: "belt", name: "Merkle Mountain Belt"},
    {key: "growing-depth-merkle-tree", class: "growing", name: "Growing-depth Merkle tree"}
  ] as $series
| [
    $series[]
    | . as $accumulator
    | . + {points: [
        $exponents[] as $exponent
        | $estimates[]
        | select(.accumulator == $accumulator.key and .operation == $operation and .parameter == "2_\($exponent)")
        | {exponent: $exponent, time}
      ]}
  ] as $lines
| ([$lines[].points[].time] | max) as $largestTime
| ([tickStep($largestTime)] | first) as $step
| ($largestTime / $step | ceil | . * $step) as $axisTop
| def x($exponent): $left + ($exponent - $exponents[0]) / ($exponents[-1] - $exponents[0]) * ($right - $left) | round;
  def y($time): $bottom - $time / $axisTop * ($bottom - $top) | round;
  "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 46 720 346\" width=\"720\" font-family=\"-apple-system, BlinkMacSystemFont, Segoe UI, Helvetica, Arial, sans-serif\" font-size=\"13\">",
  "<style>",
  ".bg{fill:#ffffff}.text{fill:#1f2328}.muted{fill:#59636e}.grid{stroke:#d1d9e0}",
  ".belt{stroke:#0969da}.growing{stroke:#bc4c00}",
  ".dot-belt{fill:#0969da}.dot-growing{fill:#bc4c00}.dot-belt,.dot-growing{stroke:#ffffff}",
  ".value{font-variant-numeric:tabular-nums}",
  "@media (prefers-color-scheme: dark){",
  ".bg{fill:#0d1117}.text{fill:#e6edf3}.muted{fill:#9198a1}.grid{stroke:#3d444d}",
  ".belt{stroke:#4493f8}.growing{stroke:#db6d28}",
  ".dot-belt{fill:#4493f8}.dot-growing{fill:#db6d28}.dot-belt,.dot-growing{stroke:#0d1117}}",
  "</style>",
  "<rect class=\"bg\" y=\"46\" width=\"720\" height=\"346\" rx=\"8\"/>",
  (
    [{class: "belt", label: "Merkle Mountain Belt", x: 16}, {class: "growing", label: "Growing-depth Merkle tree", x: 200}]
    | .[]
    | "<line class=\"\(.class)\" x1=\"\(.x)\" y1=\"68\" x2=\"\(.x + 20)\" y2=\"68\" stroke-width=\"2\"/>",
      "<text class=\"muted\" x=\"\(.x + 26)\" y=\"72\" font-size=\"12\">\(.label)</text>"
  ),
  (
    range(0; $axisTop + $step / 2; $step) as $tick
    | (($tick * 1000 | round) / 1000) as $tick
    | "<line class=\"grid\" x1=\"\($left)\" y1=\"\(y($tick))\" x2=\"\($right)\" y2=\"\(y($tick))\" stroke-width=\"1\"/>",
      "<text class=\"muted value\" x=\"\($left - 8)\" y=\"\(y($tick) + 4)\" font-size=\"12\" text-anchor=\"end\">\(if $tick == 0 then "0" else "\($tick) µs" end)</text>"
  ),
  (
    $exponents[]
    | "<text class=\"muted\" x=\"\(x(.))\" y=\"\($bottom + 20)\" font-size=\"12\" text-anchor=\"middle\">2\(superscript)</text>"
  ),
  "<text class=\"muted\" x=\"\(($left + $right) / 2)\" y=\"\($bottom + 42)\" font-size=\"12\" text-anchor=\"middle\">Leaves in the accumulator</text>",
  (
    $lines[]
    | . as $line
    | "<polyline class=\"\(.class)\" fill=\"none\" stroke-width=\"2\" stroke-linejoin=\"round\" points=\"\([.points[] | "\(x(.exponent)),\(y(.time))"] | join(" "))\"/>",
      (.points[] | "<circle class=\"dot-\($line.class)\" cx=\"\(x(.exponent))\" cy=\"\(y(.time))\" r=\"4\" stroke-width=\"2\"/>")
  ),
  # The end values, at least 15 pixels apart.
  (
    [$lines[] | {name, y: y(.points[-1].time), time: .points[-1].time}]
    | sort_by(.y)
    | reduce .[] as $value ([]; . + [$value + {y: ([$value.y, ((.[-1].y // -100) + 15)] | max)}])
    | .[]
    | "<text class=\"text value\" x=\"\($right + 10)\" y=\"\(.y + 4)\" font-size=\"12\">\(.name) \(.time | microseconds)</text>"
  ),
  "</svg>"
