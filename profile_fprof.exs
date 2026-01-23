# fprof profiling script for Mangle
# Run with: mix run profile_fprof.exs

# Ensure :tools application is available for :fprof
Application.ensure_all_started(:tools)

program_path = "examples/vowel_rotate.mangle"
words_file = "/usr/share/dict/words"

IO.puts("Loading program: #{program_path}")
{:ok, source} = File.read(program_path)
{:ok, %{program: program, labels: _labels}} = Mangle.Parser.parse(source)

IO.puts("Loading words from: #{words_file}")
words =
  words_file
  |> File.stream!()
  |> Enum.map(&String.trim/1)
  |> Enum.take(1000)  # Limit to first 1000 words for reasonable profiling time

IO.puts("Profiling #{length(words)} words...")

# Start fprof
:fprof.trace(:start)

# Run the program
_results = Mangle.Harness.run(program, words)

# Stop tracing and analyze
:fprof.trace(:stop)
:fprof.profile()
:fprof.analyse(dest: ~c"fprof_results.txt", sort: :own)

IO.puts("\nProfiling complete!")
IO.puts("Results written to: fprof_results.txt")
IO.puts("Run 'cat fprof_results.txt | head -100' to see top results")
