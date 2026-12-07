class PlayersTprJob < ApplicationJob
  queue_as :default

  def perform(standings)
    Rails.logger.info "PlayersTprJob: Starting job to update players' TPR with #{standings.length} standings"

    standings.each_with_index do |standing, idx|
      player_link = standing[:player_link]
      if player_link.nil? || player_link.empty?
        Rails.logger.warn "PlayersTprJob: Skipping standing no #{standing[:no]} due to missing link"
        next
      end
      tpr = ChessResults.extract_tpr_from_link(player_link)
      broadcast_result(standing[:no], tpr)
      Rails.logger.info "PlayersTprJob: Updated TPR for #{standing[:no]}: #{tpr}"
    end
  end

  private
  def broadcast_result standing_no, tpr
    ActionCable.server.broadcast "tpr_updated", {
      standing_no: standing_no,
      tpr: tpr
    }
  end
end
