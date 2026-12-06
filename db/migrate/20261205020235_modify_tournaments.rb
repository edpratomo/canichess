class ModifyTournaments < ActiveRecord::Migration[6.1]
  def up
    add_column :tournaments, :cr_starting_rank_link, :text
  end

  def down
    remove_column :tournaments, :cr_starting_rank_link
  end
end
