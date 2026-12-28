# Runs the draft league's own tests with the rest of the site's.
require 'test_helper'

Dir[Rails.root.join("engines/mtg/test/**/*_test.rb")].sort.each { |file| require file }
