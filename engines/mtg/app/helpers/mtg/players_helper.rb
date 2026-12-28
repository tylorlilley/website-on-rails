module Mtg
  module PlayersHelper
    # Returns the names of the player's totals that estimates were used for
    def estimated_totals
      own, names = [@total], []
      names += ["Total W-L-D", "Match Points", "Match Win %"] if estimated?(own, "Record")
      names += ["Game Points"] if estimated?(own, "GP")
      names += ["Game Win %"] if estimated?(own, "GW%", "GP")
      names += ["Rank"] if estimated_rank?
      faced = estimated?(own, "OMW%") # who they faced is an estimate
      names += ["Total Opponent Match Win %"] if faced || estimated?(@opponents, "Record")
      names += ["Total Opponent Game Win %"] if faced || estimated?(@opponents, "GW%", "GP")
      names
    end

    # Returns whether one of these parts of a standing is an estimate for any of these totals. See Event.estimates_in
    def estimated?(totals, *parts)
      totals.flat_map(&:decks).any? do |deck|
        parts.any? { |part| deck.estimated?(part) && @estimates.fetch(part, @events).include?(deck.event) }
      end
    end

    # Returns whether estimated points decided the player's rank. Match points only do that for players who are tied
    # on league points, and game points for the ones who are tied on both
    def estimated_rank?
      %w[Record GP].each.with_index(1).any? do |part, known|
        tied = @totals.select { |total| total.score.first(known) == @total.score.first(known) }
        tied.many? && estimated?(tied, part)
      end
    end

    # Returns the average of these numbers, or nothing without any
    def average(numbers)
      numbers.sum / numbers.size if numbers.any?
    end
  end
end
