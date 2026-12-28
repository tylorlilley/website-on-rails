class CreateMtgTables < ActiveRecord::Migration[8.1]
  def change
    create_table :mtg_sets do |t|
      t.string :name, null: false, index: { unique: true }
    end

    create_table :mtg_players do |t|
      t.string :name, null: false, index: { unique: true }
    end

    # An event's number is season.group.game, such as 5.0.6. The group is 0 when not used.
    create_table :mtg_events do |t|
      t.integer :season, null: false
      t.integer :group, null: false, default: 0
      t.integer :game, null: false
      t.date :date, null: false
      t.boolean :multiplayer, null: false, default: false
      t.string :final_pairing
      t.timestamps
      t.boolean :actual_packs # booster packs, not a cube. Empty when it wasn't recorded.
      t.string :location
      t.integer :round_minutes # 0 when rounds had no time limit. Empty when it wasn't recorded.
      t.string :first_pairing # Random or Seating. Empty when it wasn't recorded.
      t.datetime :started_at # this and `finished_at` are only there when it was played with the draft tool
      t.datetime :finished_at
      t.boolean :full_swiss, null: false, default: false # everyone plays everyone else, which is only for 1v1
      t.index [:season, :group, :game], unique: true
    end

    create_table :mtg_event_sets do |t|
      event_reference t
      t.references :set, null: false, foreign_key: { to_table: :mtg_sets }
      t.integer :position, null: false
    end

    # A player's deck in an event, and where it finished. Everyone in an event has one, even
    # when its colors and name weren't recorded.
    create_table :mtg_decks do |t|
      event_reference t
      t.references :player, null: false, foreign_key: { to_table: :mtg_players }
      t.string :colors # letters in WUBRG order, such as "UR"
      t.string :name
      t.integer :place, null: false
      t.integer :wins, null: false
      t.integer :losses, null: false
      t.integer :draws, null: false
      t.integer :match_points, null: false
      t.decimal :opponents_match_win, precision: 4, scale: 1
      t.decimal :game_win, precision: 4, scale: 1
      t.decimal :opponents_game_win, precision: 4, scale: 1
      t.integer :game_points, null: false
      t.integer :league_points, null: false
      t.boolean :bye, null: false, default: false # had a bye in one of the rounds
      t.boolean :dropped, null: false, default: false # left before the event was over
      t.string :estimated # what isn't certain in an old draft with missing records, such as "Place, GP"
      t.index [:event_id, :player_id], unique: true
    end

    create_table :mtg_rounds do |t|
      event_reference t
      t.integer :number, null: false
      t.string :estimated # "matches" or "scores" in an old draft with missing records
      t.datetime :started_at # only when it was played with the draft tool
    end

    create_table :mtg_matches do |t|
      t.references :round, null: false, foreign_key: { to_table: :mtg_rounds, on_delete: :cascade }
      t.integer :position, null: false
    end

    # One row for each deck in a match: 2 in a 1v1 match, up to 5 in multiplayer, 1 for a bye.
    create_table :mtg_match_decks do |t|
      t.references :match, null: false, foreign_key: { to_table: :mtg_matches, on_delete: :cascade }
      t.references :deck, null: false, foreign_key: { to_table: :mtg_decks, on_delete: :cascade }
      t.integer :games_won, null: false
      t.integer :games_lost, null: false
      t.integer :games_tied, null: false
      t.string :result, null: false
    end

    # The event being played right now. `state` is everything the draft tool knows about it, as JSON,
    # and `version` goes up with each change. Once it is saved, `event` is the saved one.
    create_table :mtg_live_events do |t|
      t.references :event, foreign_key: { to_table: :mtg_events, on_delete: :cascade }
      t.boolean :only, null: false, default: true, index: { unique: true } # so that there can't be two
      t.text :state, null: false
      t.integer :version, null: false, default: 1
      t.boolean :timer_running, null: false, default: false
      t.integer :timer_elapsed, null: false, default: 0 # milliseconds, at the time in `timer_set_at`
      t.datetime :timer_set_at, null: false
      t.timestamps
      t.json :round_starts, null: false, default: {} # when each round started, by its number
    end
  end

  private

  # Deleting an event also deletes everything recorded for it.
  def event_reference(table)
    table.references :event, null: false, foreign_key: { to_table: :mtg_events, on_delete: :cascade }
  end
end
