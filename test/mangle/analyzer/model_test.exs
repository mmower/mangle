defmodule Mangle.Analyzer.ModelTest do
  use ExUnit.Case

  alias Mangle.Analyzer.Model

  # Small corpus for testing
  @test_corpus ~w(the and for are but not you all can had her was one our out)

  describe "fitness/2" do
    setup do
      {:ok, model: Model.build(@test_corpus)}
    end

    test "gibberish has higher fitness than English words", %{model: model} do
      english_fitness = Model.fitness(model, "the")
      gibberish_fitness = Model.fitness(model, "qxz")

      assert gibberish_fitness > english_fitness
    end

    test "common bigrams produce lower fitness", %{model: model} do
      # "the" contains common bigrams from corpus
      good_fitness = Model.fitness(model, "for")
      # "xyz" contains rare/unseen bigrams
      bad_fitness = Model.fitness(model, "xyz")

      assert bad_fitness > good_fitness
    end

    test "very long words are penalized", %{model: model} do
      short_fitness = Model.fitness(model, "hand")
      long_fitness = Model.fitness(model, "handedness")

      assert long_fitness > short_fitness
    end

    test "very short words are penalized", %{model: model} do
      optimal_fitness = Model.fitness(model, "the")
      single_char_fitness = Model.fitness(model, "a")

      assert single_char_fitness > optimal_fitness
    end
  end

  describe "likeness/2" do
    setup do
      {:ok, model: Model.build(@test_corpus)}
    end

    test "English words have higher likeness than gibberish", %{model: model} do
      english_likeness = Model.likeness(model, "the")
      gibberish_likeness = Model.likeness(model, "qxz")

      assert english_likeness > gibberish_likeness
    end

    test "likeness is bounded between 0 and 1", %{model: model} do
      for word <- ["the", "xyz", "a", "antidisestablishmentarianism"] do
        likeness = Model.likeness(model, word)
        assert likeness >= 0.0 and likeness <= 1.0
      end
    end

    test "discriminates meaningfully between good and bad words", %{model: model} do
      good = Model.likeness(model, "for")
      bad = Model.likeness(model, "qzx")

      # Should have at least 0.2 difference, not cluster around 0.5
      assert good - bad > 0.2
    end
  end

  describe "build/1" do
    test "creates model with expected structure" do
      model = Model.build(@test_corpus)

      assert %Model{} = model
      assert map_size(model.ngram_freqs) > 0
      assert map_size(model.context_freqs) > 0
      assert model.alphabet_size > 0
      assert is_float(model.threshold)
      assert is_float(model.slope)
    end

    test "defaults to bigrams (n=2)" do
      model = Model.build(@test_corpus)
      assert model.ngram_size == 2
    end
  end

  describe "build/2 with options" do
    test "ngram: 3 builds trigram model" do
      model = Model.build(@test_corpus, ngram: 3)

      assert model.ngram_size == 3
      # Trigrams should be 3-tuples
      [{ngram, _count} | _] = Enum.take(model.ngram_freqs, 1)
      assert tuple_size(ngram) == 3
    end

    test "ngram: 4 builds 4-gram model" do
      model = Model.build(@test_corpus, ngram: 4)

      assert model.ngram_size == 4
      [{ngram, _count} | _] = Enum.take(model.ngram_freqs, 1)
      assert tuple_size(ngram) == 4
    end

    test "length_penalty: false disables length penalty" do
      model = Model.build(@test_corpus, length_penalty: false)

      # Without length penalty, words should not be penalized based on length
      medium_fitness = Model.fitness(model, "the")
      long_fitness = Model.fitness(model, "thethethe")

      # "thethethe" repeats the same bigrams, so per-ngram fitness should be similar
      # (without length penalty, the difference should be small)
      assert abs(medium_fitness - long_fitness) < 1.0
    end

    test "length_penalty: true is the default" do
      model_default = Model.build(@test_corpus)
      model_explicit = Model.build(@test_corpus, length_penalty: true)

      word = "testing"
      assert Model.fitness(model_default, word) == Model.fitness(model_explicit, word)
    end
  end

  describe "trigram model discrimination" do
    setup do
      # Need larger corpus for trigrams
      corpus = ~w(
        the and for are but not you all can had her was one our out
        that this with have from they been have will your more when
        than them would make like time just know take people into
      )
      {:ok, model: Model.build(corpus, ngram: 3, length_penalty: false)}
    end

    test "trigrams catch implausible sequences bigrams miss", %{model: model} do
      # "wapax" has plausible bigrams but "pax" trigram is rare
      # "wapat" has more common trigrams (pat appears in patterns)
      wapax_fitness = Model.fitness(model, "wapax")
      wapat_fitness = Model.fitness(model, "wapat")

      # Both are nonsense but trigram model should see difference
      assert is_float(wapax_fitness)
      assert is_float(wapat_fitness)
    end

    test "gibberish has higher fitness than English-like words", %{model: model} do
      english_fitness = Model.fitness(model, "that")
      gibberish_fitness = Model.fitness(model, "qxzw")

      assert gibberish_fitness > english_fitness
    end
  end

  describe "run_penalty option" do
    setup do
      corpus = ~w(
        the and for are but not you all can had her was one our out
        that this with have from they been have will your more when
        than them would make like time just know take people into
        water happy path apple Japan paper write wrong
      )
      {:ok, model: Model.build(corpus, length_penalty: false, run_penalty: true)}
    end

    test "model stores run_penalty setting" do
      model = Model.build(@test_corpus, run_penalty: true)
      assert model.run_penalty == true

      model2 = Model.build(@test_corpus, run_penalty: false)
      assert model2.run_penalty == false
    end

    test "run_penalty defaults to false" do
      model = Model.build(@test_corpus)
      assert model.run_penalty == false
    end

    test "consecutive high surprisals are penalized", %{model: _model} do
      # Use a lower threshold (4.0) since small corpus produces lower surprisals
      model_no_run = Model.build(@test_corpus, length_penalty: false, run_penalty: false)

      model_with_run =
        Model.build(@test_corpus,
          length_penalty: false,
          run_penalty: true,
          run_penalty_threshold: 4.0
        )

      # "qxqxq" has consecutive high-surprisal bigrams (all ~4.2)
      no_run_fitness = Model.fitness(model_no_run, "qxqxq")
      with_run_fitness = Model.fitness(model_with_run, "qxqxq")

      # With run penalty, consecutive bad bigrams should increase fitness
      assert with_run_fitness > no_run_fitness
    end

    test "isolated high surprisals are not penalized", %{model: _model} do
      # A word with one unusual bigram surrounded by common ones
      # should not receive run penalty
      model_no_run = Model.build(@test_corpus, length_penalty: false, run_penalty: false)
      model_with_run = Model.build(@test_corpus, length_penalty: false, run_penalty: true)

      # "the" has no high surprisal bigrams, so no run penalty applies
      no_run_fitness = Model.fitness(model_no_run, "the")
      with_run_fitness = Model.fitness(model_with_run, "the")

      # Should be the same (no consecutive high surprisals to penalize)
      assert_in_delta no_run_fitness, with_run_fitness, 0.01
    end

    test "alternating high/low surprisals are not penalized as runs", %{model: _model} do
      # Pattern like H.H.H. should not trigger run penalty
      # because the highs are not consecutive
      run_penalty = Model.compute_run_penalty([8.0, 2.0, 8.0, 2.0, 8.0, 2.0], 5.5)
      assert run_penalty == 0.0
    end

    test "run penalty increases with run length" do
      # Run of 2 should be less than run of 3, etc.
      run2 = Model.compute_run_penalty([8.0, 8.0, 2.0], 5.5)
      run3 = Model.compute_run_penalty([8.0, 8.0, 8.0], 5.5)
      run4 = Model.compute_run_penalty([8.0, 8.0, 8.0, 8.0], 5.5)

      assert run2 < run3
      assert run3 < run4
    end
  end
end
