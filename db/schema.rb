# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema.define(version: 2026_12_23_234500) do

  create_table "games", force: :cascade do |t|
    t.string "name"
    t.date "date"
    t.string "tagline"
    t.string "filename"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.integer "image_width"
    t.integer "image_height"
    t.string "slug"
    t.boolean "mac_version"
    t.boolean "itch"
  end

  create_table "mtg_decks", force: :cascade do |t|
    t.integer "event_id", null: false
    t.integer "player_id", null: false
    t.string "colors"
    t.string "name"
    t.integer "place", null: false
    t.integer "wins", null: false
    t.integer "losses", null: false
    t.integer "draws", null: false
    t.integer "match_points", null: false
    t.decimal "opponents_match_win", precision: 4, scale: 1
    t.decimal "game_win", precision: 4, scale: 1
    t.decimal "opponents_game_win", precision: 4, scale: 1
    t.integer "game_points", null: false
    t.integer "league_points", null: false
    t.boolean "bye", default: false, null: false
    t.boolean "dropped", default: false, null: false
    t.string "estimated"
    t.index ["event_id", "player_id"], name: "index_mtg_decks_on_event_id_and_player_id", unique: true
    t.index ["event_id"], name: "index_mtg_decks_on_event_id"
    t.index ["player_id"], name: "index_mtg_decks_on_player_id"
  end

  create_table "mtg_event_sets", force: :cascade do |t|
    t.integer "event_id", null: false
    t.integer "set_id", null: false
    t.integer "position", null: false
    t.index ["event_id"], name: "index_mtg_event_sets_on_event_id"
    t.index ["set_id"], name: "index_mtg_event_sets_on_set_id"
  end

  create_table "mtg_events", force: :cascade do |t|
    t.integer "season", null: false
    t.integer "group", default: 0, null: false
    t.integer "game", null: false
    t.date "date", null: false
    t.boolean "multiplayer", default: false, null: false
    t.string "final_pairing"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.boolean "actual_packs"
    t.string "location"
    t.integer "round_minutes"
    t.string "first_pairing"
    t.datetime "started_at", precision: 6
    t.datetime "finished_at", precision: 6
    t.boolean "full_swiss", default: false, null: false
    t.index ["season", "group", "game"], name: "index_mtg_events_on_season_and_group_and_game", unique: true
  end

  create_table "mtg_live_events", force: :cascade do |t|
    t.integer "event_id"
    t.boolean "only", default: true, null: false
    t.text "state", null: false
    t.integer "version", default: 1, null: false
    t.boolean "timer_running", default: false, null: false
    t.integer "timer_elapsed", default: 0, null: false
    t.datetime "timer_set_at", precision: 6, null: false
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.json "round_starts", default: {}, null: false
    t.index ["event_id"], name: "index_mtg_live_events_on_event_id"
    t.index ["only"], name: "index_mtg_live_events_on_only", unique: true
  end

  create_table "mtg_match_decks", force: :cascade do |t|
    t.integer "match_id", null: false
    t.integer "deck_id", null: false
    t.integer "games_won", null: false
    t.integer "games_lost", null: false
    t.integer "games_tied", null: false
    t.string "result", null: false
    t.index ["deck_id"], name: "index_mtg_match_decks_on_deck_id"
    t.index ["match_id"], name: "index_mtg_match_decks_on_match_id"
  end

  create_table "mtg_matches", force: :cascade do |t|
    t.integer "round_id", null: false
    t.integer "position", null: false
    t.index ["round_id"], name: "index_mtg_matches_on_round_id"
  end

  create_table "mtg_players", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_mtg_players_on_name", unique: true
  end

  create_table "mtg_rounds", force: :cascade do |t|
    t.integer "event_id", null: false
    t.integer "number", null: false
    t.string "estimated"
    t.datetime "started_at", precision: 6
    t.index ["event_id"], name: "index_mtg_rounds_on_event_id"
  end

  create_table "mtg_sets", force: :cascade do |t|
    t.string "name", null: false
    t.index ["name"], name: "index_mtg_sets_on_name", unique: true
  end

  create_table "posts", force: :cascade do |t|
    t.string "title"
    t.date "date"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.string "slug"
  end

  add_foreign_key "mtg_decks", "mtg_events", column: "event_id", on_delete: :cascade
  add_foreign_key "mtg_decks", "mtg_players", column: "player_id"
  add_foreign_key "mtg_event_sets", "mtg_events", column: "event_id", on_delete: :cascade
  add_foreign_key "mtg_event_sets", "mtg_sets", column: "set_id"
  add_foreign_key "mtg_live_events", "mtg_events", column: "event_id", on_delete: :cascade
  add_foreign_key "mtg_match_decks", "mtg_decks", column: "deck_id", on_delete: :cascade
  add_foreign_key "mtg_match_decks", "mtg_matches", column: "match_id", on_delete: :cascade
  add_foreign_key "mtg_matches", "mtg_rounds", column: "round_id", on_delete: :cascade
  add_foreign_key "mtg_rounds", "mtg_events", column: "event_id", on_delete: :cascade
end
