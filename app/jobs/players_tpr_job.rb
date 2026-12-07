class PlayersTprJob < ApplicationJob
  queue_as :default

  def perform(standings)
    Rails.logger.info "PlayersTprJob: Starting job to update players' TPR with #{standings.length} standings"

    standings.each_with_index do |player_link, idx|
      tpr = ChessResults.extract_tpr_from_link(player_link)
      broadcast_result(idx + 1, tpr)
      Rails.logger.info "PlayersTprJob: Updated TPR for #{idx + 1}: #{tpr}"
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
