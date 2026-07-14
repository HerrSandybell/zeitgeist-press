class CreateSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :settings do |t|
      t.text :anthropic_api_key

      t.timestamps
    end
  end
end
