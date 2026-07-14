class AddFoundingYearToNewspapers < ActiveRecord::Migration[8.1]
  def change
    add_column :newspapers, :founding_year, :integer
  end
end
