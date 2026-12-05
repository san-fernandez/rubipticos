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

ActiveRecord::Schema[8.1].define(version: 2026_12_05_120300) do
  create_table "blocked_names", force: :cascade do |t|
    t.string "term", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["term"], name: "index_blocked_names_on_term", unique: true
  end

  create_table "cryptics", force: :cascade do |t|
    t.string "source_id", null: false
    t.text "statement", null: false
    t.string "enumeration", null: false
    t.string "answer", null: false
    t.json "definitions", default: [], null: false
    t.json "indicators", default: [], null: false
    t.json "material", default: [], null: false
    t.string "cryptic_type", null: false
    t.string "difficulty", null: false
    t.text "help"
    t.text "explanation"
    t.string "author"
    t.string "origin"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "daily_candidate", default: false, null: false
    t.boolean "missing_from_source", default: false, null: false
    t.index ["difficulty", "active"], name: "index_cryptics_on_difficulty_and_active"
    t.index ["source_id"], name: "index_cryptics_on_source_id", unique: true
    t.check_constraint "cryptic_type IN ('anagrama', 'oculta', 'charada', 'contenedor', 'inversion', 'supresion', 'homofono', 'doble_definicion', 'iniciales', 'finales', 'sustitucion', 'simbolos', 'combinada')", name: "cryptics_type_check"
    t.check_constraint "difficulty IN ('facil', 'medio', 'avanzado')", name: "cryptics_difficulty_check"
  end

  create_table "daily_picks", force: :cascade do |t|
    t.date "date", null: false
    t.integer "cryptic_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cryptic_id"], name: "index_daily_picks_on_cryptic_id"
    t.index ["date"], name: "index_daily_picks_on_date", unique: true
  end

  create_table "difficulty_settings", force: :cascade do |t|
    t.string "difficulty", null: false
    t.decimal "multiplier", precision: 4, scale: 2, null: false
    t.integer "reference_seconds", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["difficulty"], name: "index_difficulty_settings_on_difficulty", unique: true
    t.check_constraint "difficulty IN ('facil', 'medio', 'avanzado')", name: "difficulty_settings_difficulty_check"
    t.check_constraint "multiplier > 0 AND multiplier <= 5", name: "difficulty_settings_multiplier_check"
    t.check_constraint "reference_seconds > 0", name: "difficulty_settings_reference_seconds_check"
  end

  create_table "games", force: :cascade do |t|
    t.integer "player_id", null: false
    t.integer "cryptic_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.integer "attempts_count", default: 0, null: false
    t.integer "hints_used", default: 0, null: false
    t.integer "elapsed_seconds"
    t.integer "points", default: 0, null: false
    t.boolean "daily", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cryptic_id"], name: "index_games_on_cryptic_id"
    t.index ["player_id", "cryptic_id"], name: "index_games_on_player_id_and_cryptic_id", unique: true
    t.index ["player_id", "status"], name: "index_games_on_player_id_and_status"
    t.index ["player_id"], name: "index_games_on_player_id"
    t.index ["player_id"], name: "index_games_on_player_id_open", unique: true, where: "status IN ('pending', 'playing')"
    t.check_constraint "attempts_count BETWEEN 0 AND 5", name: "games_attempts_count_check"
    t.check_constraint "elapsed_seconds IS NULL OR elapsed_seconds >= 0", name: "games_elapsed_seconds_not_negative_check"
    t.check_constraint "hints_used BETWEEN 0 AND 4", name: "games_hints_used_check"
    t.check_constraint "points >= 0", name: "games_points_not_negative_check"
    t.check_constraint "status = 'pending' OR started_at IS NOT NULL", name: "games_started_at_check"
    t.check_constraint "status IN ('pending', 'playing', 'solved', 'surrendered')", name: "games_status_check"
    t.check_constraint "status NOT IN ('solved', 'surrendered') OR elapsed_seconds IS NOT NULL", name: "games_elapsed_seconds_check"
    t.check_constraint "status NOT IN ('solved', 'surrendered') OR finished_at IS NOT NULL", name: "games_finished_at_check"
  end

  create_table "players", force: :cascade do |t|
    t.string "name", null: false
    t.string "token", null: false
    t.boolean "blocked", default: false, null: false
    t.integer "current_streak", default: 0, null: false
    t.integer "best_streak", default: 0, null: false
    t.date "last_solved_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name_key", null: false
    t.index ["name_key"], name: "index_players_on_name_key", unique: true
    t.index ["token"], name: "index_players_on_token", unique: true
    t.check_constraint "current_streak >= 0 AND best_streak >= 0", name: "players_streaks_check"
    t.check_constraint "length(name) BETWEEN 3 AND 20", name: "players_name_length_check"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "settings", force: :cascade do |t|
    t.string "source_url", null: false
    t.text "welcome_text"
    t.string "last_synced_version"
    t.datetime "leaderboard_reset_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "last_synced_url"
  end

  create_table "sync_logs", force: :cascade do |t|
    t.integer "user_id"
    t.string "version"
    t.string "status", null: false
    t.integer "created_count", default: 0, null: false
    t.integer "updated_count", default: 0, null: false
    t.integer "deactivated_count", default: 0, null: false
    t.integer "rejected_count", default: 0, null: false
    t.json "rejections", default: [], null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sync_logs_on_user_id"
    t.check_constraint "status IN ('ok', 'unchanged', 'failed')", name: "sync_logs_status_check"
  end

  create_table "type_scores", force: :cascade do |t|
    t.string "cryptic_type", null: false
    t.integer "points", default: 100, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cryptic_type"], name: "index_type_scores_on_cryptic_type", unique: true
    t.check_constraint "cryptic_type IN ('anagrama', 'oculta', 'charada', 'contenedor', 'inversion', 'supresion', 'homofono', 'doble_definicion', 'iniciales', 'finales', 'sustitucion', 'simbolos', 'combinada')", name: "type_scores_type_check"
    t.check_constraint "points BETWEEN 10 AND 1000", name: "type_scores_points_check"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "score_editor", null: false
    t.boolean "active", default: true, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.check_constraint "role IN ('admin', 'score_editor')", name: "users_role_check"
  end

  add_foreign_key "daily_picks", "cryptics"
  add_foreign_key "games", "cryptics"
  add_foreign_key "games", "players"
  add_foreign_key "sessions", "users"
  add_foreign_key "sync_logs", "users"
end
