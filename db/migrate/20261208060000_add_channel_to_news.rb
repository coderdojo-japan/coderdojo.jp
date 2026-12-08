class AddChannelToNews < ActiveRecord::Migration[8.1]
  def change
    add_column :news, :channel, :string
  end
end
