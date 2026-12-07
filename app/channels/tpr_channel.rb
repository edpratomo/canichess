class TprChannel < ApplicationCable::Channel
  def subscribed
    stream_from "tpr_updated"
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end
end
