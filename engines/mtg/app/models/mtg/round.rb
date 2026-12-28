module Mtg
  class Round < ApplicationRecord
    # What had to be estimated in an old draft with missing records, with the note it is shown with:
    # who played whom, or only some of the game scores.
    ESTIMATES = { "matches" => "Estimated Match", "scores" => "Estimated Scores" }.freeze

    belongs_to :event
    has_many :matches, -> { order(:position) }, inverse_of: :round
  end
end
