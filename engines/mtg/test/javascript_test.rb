require_relative 'test_helper'

module Mtg
  # Runs the tests of the pages' own code, which are in the javascript folder.
  class JavascriptTest < ActiveSupport::TestCase
    include TestHelper

    JAVASCRIPT.glob("*_test.js").each do |file|
      test file.basename(".js").to_s.humanize do
        assert_match(/ 0 failed/, node(file))
      end
    end
  end
end
