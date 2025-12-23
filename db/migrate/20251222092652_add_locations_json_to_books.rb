class AddLocationsJsonToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :locations_json, :text
  end
end
