module Mtg
  module StandingsHelper
    # Returns how many of these events have estimated points
    def estimates_in(events)
      points, game_points = Event.estimates_in(events).values_at("Record", "GP")
      { "points" => points, "game points" => game_points - points }.filter_map do |kind, estimated|
        "#{pluralize(estimated.size, "draft")} where some #{kind} are estimates" if estimated.any?
      end.to_sentence
    end
  end
end
