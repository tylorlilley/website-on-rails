require "csv"

module Mtg
  # Saves the drafts in a CSV made by the draft tool. Each draft is three tables: its options,
  # its final standings and its rounds. A file can hold several drafts, one after another.
  #
  # Old drafts can have more columns: "Deck" and "League points" with the standings, and
  # "Estimated" with the standings and the rounds. See Deck#estimated? and Round::ESTIMATES.
  class Import
    class Error < StandardError; end

    LEAGUE_POINTS = { 1 => 4, 2 => 3, 3 => 2, 4 => 1 }.freeze # by place

    # A column that only that table has, and the columns that are saved the way they are.
    TABLES = { options: "Rounds", standings: "Place", rounds: "Round" }.freeze
    EVENT_TEXTS = { first_pairing: "First round pairing", final_pairing: "Final round pairing", location: "Location" }.freeze
    DECK_TEXTS = { colors: "Colors", name: "Deck", opponents_match_win: "OMW%", game_win: "GW%", opponents_game_win: "OGW%", estimated: "Estimated" }.freeze
    DECK_NUMBERS = { place: "Place", wins: "Wins", losses: "Losses", draws: "Draws", match_points: "MP", game_points: "GP" }.freeze
    MATCH_NUMBERS = { games_won: "Games won", games_lost: "Games lost", games_tied: "Games tied" }.freeze

    attr_reader :events, :new_players, :new_sets

    def initialize(text)
      @text = text.to_s.dup.force_encoding("UTF-8")
      @new_players, @new_sets = [], []
    end

    # Saves every draft in the file, or none if there is a problem with any of them.
    def save
      drafts = read_drafts
      @players = Player.all.index_by { |player| player.name.downcase }
      @sets = CardSet.all.index_by { |set| set.name.downcase }
      Event.transaction { @events = drafts.map { |draft| save_draft(**draft) } }
    rescue ActiveRecord::RecordNotUnique
      refuse "already exists."
    end

    private

    # Each draft's tables, as lists of rows. Tables are separated by blank lines.
    def read_drafts
      # Each file that was joined into this one can have its own byte order mark and line endings.
      tables = CSV.parse(@text.delete("\ufeff").gsub(/\r\n?/, "\n")).split { |cells| cells.all?(&:blank?) }.compact_blank
      raise Error, "No drafts were found in that file." if tables.empty?
      raise Error, "That is not a file from the draft tool." unless tables.first.first.include?(TABLES[:options])

      tables.slice_before { |header, *| header.include?(TABLES[:options]) }.map do |draft|
        TABLES.transform_values { |column| draft.select { |header, *| header.include?(column) }.flat_map { |table| rows_of(*table) } }
      end
    rescue CSV::MalformedCSVError, ArgumentError
      raise Error, "That file could not be read as a CSV."
    end

    def rows_of(header, *rows)
      rows.map { |cells| header.zip(cells.map { |cell| cell.to_s.squish }).to_h }
    end

    def save_draft(options:, standings:, rounds:)
      options = options.first or raise Error, "A draft in that file has no options."
      @number = options["Event"].to_s
      check(options, standings, rounds)

      event = Event.create!(number: @number, date: date(options), multiplayer: options["Match type"] == "Multiplayer", round_minutes: minutes(options),
        full_swiss: options["Full swiss"].to_s.casecmp?("yes"), actual_packs: { "yes" => true, "no" => false }[options["Actual packs"].to_s.downcase],
        **texts(options, EVENT_TEXTS))
      save_sets(event, options["Format"].to_s)
      decks = save_decks(event, standings, rounds)
      save_rounds(event, rounds, decks)
      event
    end

    def check(options, standings, rounds)
      raise Error, "An event number should look like 6.0.1." unless @number.match?(/\A\d+\.\d+\.\d+\z/)

      names = standings.map { |row| row["Player"].to_s.downcase }
      refuse "has no standings." if names.empty?
      refuse "has the same player twice." if names.uniq.size < names.size

      finished = rounds.any? && rounds.all? { |row| MatchDeck::RESULTS.include?(row["Result"]) }
      refuse "is not finished." unless finished && rounds.map { |row| row["Round"] }.uniq.size == options["Rounds"].to_i
    end

    def save_sets(event, format)
      names = format.split(/\s*\+\s*/).compact_blank.map { |name| CardSet.full_name(name) }.uniq(&:downcase)
      sets = names.map { |name| @sets[name.downcase] ||= CardSet.create!(name: name).tap { @new_sets << name } }
      event.event_sets.insert_all!(sets.map.with_index(1) { |set, position| { set_id: set.id, position: position } }) if sets.any?
    end

    # Each player's deck, with where it finished. Byes come from the rounds, so that they always agree with them.
    # Returns the ids of the decks by player.
    def save_decks(event, standings, rounds)
      byes = rounds.select { |row| row["Result"] == "Bye" }.map { |row| row["Player"].downcase }
      event.decks.insert_all!(standings.map do |row|
        { player_id: player(row["Player"]).id, **texts(row, DECK_TEXTS), **numbers(row, DECK_NUMBERS), league_points: league_points(row),
          bye: byes.include?(row["Player"].downcase), dropped: row["Dropped"].to_s.casecmp?("yes") }
      end, returning: %i[player_id id]).rows.to_h
    end

    # Someone who dropped before playing a match earns none, even in an event with 4 players.
    def league_points(row)
      return whole(row, "League points") if row["League points"].present?
      %w[Wins Losses Draws].all? { |column| whole(row, column).zero? } ? 0 : LEAGUE_POINTS.fetch(whole(row, "Place"), 0)
    end

    # The file has one row for each player in each round. Rows with the same round and table
    # are one match, and a bye has no table.
    def save_rounds(event, rows, decks)
      rounds = rows.group_by { |row| whole(row, "Round") }
      round_ids = event.rounds.insert_all!(rounds.map do |number, (row)|
        { number: number, estimated: row["Estimated"].presence }
      end, returning: %i[number id]).rows.to_h

      # Each match's rows, by its round and its position in it.
      matches = rounds.flat_map do |number, round_rows|
        round_rows.group_by { |row| row["Table"].presence || row["Player"] }.values.map.with_index(1) { |match, i| [[round_ids[number], i], match] }
      end.to_h
      match_ids = Match.insert_all!(matches.keys.map { |round_id, position| { round_id: round_id, position: position } }, returning: %i[round_id position id]).rows

      MatchDeck.insert_all!(match_ids.flat_map do |*match, match_id|
        matches[match].map do |row|
          deck_id = decks[@players[row["Player"].downcase]&.id] or refuse "has no standing for #{row["Player"]}."
          { match_id: match_id, deck_id: deck_id, result: row["Result"], **numbers(row, MATCH_NUMBERS) }
        end
      end)
    end

    def player(name)
      @players[name.downcase] ||= Player.create!(name: name).tap { @new_players << name }
    rescue ActiveRecord::RecordInvalid
      refuse "needs a first and last name for #{name.presence || "a player with no name"}."
    end

    def texts(row, columns)
      columns.transform_values { |column| row[column].presence }
    end

    def numbers(row, columns)
      columns.transform_values { |column| whole(row, column) }
    end

    def whole(row, column)
      Integer(row[column].to_s, 10)
    rescue ArgumentError
      refuse "needs a whole number in the #{column} column for #{row["Player"]}."
    end

    def date(options)
      Date.iso8601(options["Date"].to_s)
    rescue Date::Error
      refuse "needs a date like 2026-12-31."
    end

    # The time limit for each round, or nothing when it wasn't recorded.
    def minutes(options)
      Integer(options["Round minutes"], 10) if options["Round minutes"].present?
    rescue ArgumentError
      refuse "needs a whole number of round minutes."
    end

    def refuse(problem)
      raise Error, "#{@number} #{problem}"
    end
  end
end
