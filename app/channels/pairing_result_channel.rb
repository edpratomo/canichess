class PairingResultChannel < ApplicationCable::Channel
  def subscribed
    stream_from "pairing_result_updated"
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end
end
