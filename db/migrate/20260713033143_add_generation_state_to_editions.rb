class AddGenerationStateToEditions < ActiveRecord::Migration[8.1]
  def change
    add_column :editions, :generation_status, :string, default: "ready", null: false
    add_column :editions, :generation_spec, :text
    add_column :editions, :generation_error, :string
  end
end
