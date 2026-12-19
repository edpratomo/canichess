class PairingResultJob < ApplicationJob
  queue_as :default

  def perform(round, current_pairing_link, expires_at)
    if Time.current >= expires_at
      Rails.logger.info "PairingResultJob: Job for #{round} have expired."
      return
    end

    Rails.logger.info "PairingResultJob: Starting job to update results for pairings for #{round}"

    is_completed = true
    results = {}

    # Do something later
    ChessResults.parse_pairings_table(current_pairing_link) do |pairing|
      if pairing[:black][:name] =~ /not paired/i or pairing[:white][:name] =~ /not paired/i
        Rails.logger.info "PairingResultJob: Skipping pairing with unpaired player: #{pairing.inspect}"
        next
      end
      if pairing[:result].empty?
        is_completed = false
      else
        results[pairing[:bo]] = pairing[:result]
      end
    end

    broadcast_result(round, results)

    unless is_completed
      Rails.logger.info "PairingResultJob: Pairings for #{round} are not completed yet. Re-enqueueing job."
      self.class.set(wait: 10.minutes).perform_later(round, current_pairing_link, expires_at)
    else
      Rails.logger.info "PairingResultJob: Pairings for #{round} are completed."
    end
  end

  private
  def broadcast_result round, results
    ActionCable.server.broadcast "pairing_result_updated", {
      round: round,
      results: results
    }
  end
end
