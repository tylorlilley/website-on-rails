module Mtg
  # One draft. Its number is season.group.game, such as 5.0.6. A group is some of the season's drafts
  # that belong together, often a month's. It is 0 when not used.
  class Event < ApplicationRecord
    FIRST_NEW_SEASON = 6 # the ones before it are the old league's
    SEASON_NAMES = {
      1 => "Early Beginnings",
      2 => "Thursday Night Magic #1",
      3 => "Thursday Night Magic #2",
      4 => "Thursday Night Magic #3",
      5 => "The In Between",
      6 => "10th Year Anniversary"
    }.freeze

    # What the filters and an event's page call each of its `options`.
    OPTIONS = { type: "Match Type", rounds: "Rounds", swiss: "Full Swiss", timer: "Round Timer", first: "First Round Pairings", pairing: "Final Round Pairings", packs: "Pack Type", location: "Location" }.freeze

    has_many :event_sets, -> { order(:position) }
    has_many :sets, through: :event_sets
    has_many :rounds, -> { order(:number) }, inverse_of: :event
    has_many :decks, -> { order(:place, :id) }, inverse_of: :event # the event's standings

    scope :chronological, -> { order(:date, :season, :group, :game) }

    def self.find_by_number!(number)
      find_by!(%i[season group game].zip(number.split(".")).to_h)
    end

    def self.numbers
      pluck(:season, :group, :game).map { |parts| parts.join(".") }
    end

    # The ids of the events that used each mix of sets, such as "Ravnica + Guildpact".
    def self.ids_by_sets
      includes(:sets).group_by(&:set_names).except("").transform_values { |events| events.map(&:id) }
    end

    # The given events that make someone's added up records ("Record") or game points ("GP") an estimate. What a
    # group's old drafts add up to is exact, so they only do that when the given events are missing some of them.
    def self.estimates_in(events)
      %w[Record GP].index_with do |part|
        drafts = where(id: Deck.where("estimated LIKE ?", "%#{part}%").select(:event_id))
        drafts.group_by { |event| [event.season, event.group] }.values.select { |group| (group - events).any? }.flatten & events
      end
    end

    # Each season with the dates of its first and last drafts.
    def self.seasons
      chronological.pluck(:season, :date).group_by(&:first).sort.map { |season, drafts| [season, *drafts.map(&:last).minmax] }
    end

    # Where each season's drafts were, in the order that the places were first used.
    def self.season_locations
      chronological.where.not(location: nil).pluck(:season, :location).uniq.group_by(&:first).transform_values { |drafts| drafts.map(&:last) }
    end

    # Such as "Season 5 - The In Between", or just "Season 7" for one without a name.
    def self.season_title(season)
      ["Season #{season}", SEASON_NAMES[season]].compact.join(" - ")
    end

    # The season for new drafts: the latest one, starting from season 6.
    def self.current_season
      [maximum(:season).to_i, FIRST_NEW_SEASON].max
    end

    # The group of the latest draft in each season, which is the default for new ones.
    def self.last_groups
      chronological.pluck(:season, :group).to_h
    end

    # Where the latest draft with a known location was, which is the default for new ones.
    def self.last_location
      chronological.where.not(location: nil).last&.location
    end

    def to_param
      number
    end

    def number
      [season, group, game].join(".")
    end

    def number=(number)
      self.season, self.group, self.game = number.split(".")
    end

    def previous
      Event.where('(date, season, "group", game) < (?, ?, ?, ?)', date, season, group, game).chronological.last
    end

    def next
      Event.where('(date, season, "group", game) > (?, ?, ?, ?)', date, season, group, game).chronological.first
    end

    def set_names
      sets.map { |set| sets.many? ? set.short_name : set.name }.join(" + ")
    end

    # Such as "5.0.6 - Dominaria"
    def title
      [number, set_names].compact_blank.join(" - ")
    end

    # What was chosen for each of the OPTIONS. One that wasn't recorded is left out.
    def options
      { type: multiplayer? ? "Multiplayer" : "1v1",
        rounds: rounds.size.to_s,
        swiss: full_swiss? ? "Yes" : "No",
        timer: round_minutes && (round_minutes.zero? ? "None" : "#{round_minutes} #{"Minute".pluralize(round_minutes)}"),
        first: first_pairing,
        pairing: final_pairing&.slice(/\w+/), # Random or Standings
        packs: { true => "Real Packs", false => "Set Cube" }[actual_packs],
        location: location }.compact
    end

    # The round each deck had its bye in, by deck id.
    def bye_rounds
      @bye_rounds ||= rounds_by_deck(&:bye?)
    end

    # The last round each deck was in, by deck id. One that dropped before playing has none.
    def last_rounds
      @last_rounds ||= rounds_by_deck { true }
    end

    # What had to be estimated, as its page says it. The first four places are certain in every event.
    def estimate
      return "Bottom Four" if decks.any? { |deck| deck.estimated?("Place") }
      rounds.any?(&:estimated) ? "Exact Rounds Only" : "No"
    end

    private

    def rounds_by_deck(&block)
      rounds.each_with_object({}) do |round, numbers|
        round.matches.flat_map(&:match_decks).select(&block).each { |match_deck| numbers[match_deck.deck_id] = round.number }
      end
    end
  end
end
