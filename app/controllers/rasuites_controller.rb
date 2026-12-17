class RasuitesController < ApplicationController
  skip_before_action :authenticate_user!

  layout 'pairing-plain.html.erb'
  before_action :set_current_links, only: [:index, :standings]
  after_action :enqueue_pairing_result_job, only: [:index]
  after_action :enqueue_tpr_job, only: [:standings]

  def index
    if @current_links[:pairing]
      boards = []
      current_pairing_link = @current_links[:pairing][:href]
      ChessResults.parse_pairings_table(current_pairing_link) do |pairing|
        if pairing[:black][:name] =~ /not paired/i or pairing[:white][:name] =~ /not paired/i
          Rails.logger.info "Skipping pairing with unpaired player: #{pairing.inspect}"
          next
        end
        boards << pairing
      end
      half_of_boards = (boards.length.to_f / 2).ceil
      @boards_1 = boards[0...half_of_boards]
      @boards_2 = boards[half_of_boards..-1]
      dummy_count = half_of_boards - @boards_2.length
      if dummy_count > 0
        @boards_2 += Array.new(dummy_count) { {white: {name: "\u00A0"}, black: {name: "\u00A0"} } }
      end
      @round = @current_links[:pairing][:text]
      @is_completed = boards.all? { |pairing| !pairing[:result].empty? }
      render 'index', locals: { title: "Pairings for #{@round}" }
    else
      render 'no_pairings', locals: { title: "Pairings" }
    end
  end

  def standings
    standings = []
    round = @current_links[:ranking][:text]
    Rails.logger.info "final_ranking value: #{@current_links[:final_ranking].inspect}"
    #if false
    if @current_links[:final_ranking]
      ChessResults.parse_final_ranking(@current_links[:ranking][:href]) do |player|
        standings << player
      end
      half_of_players = (standings.length.to_f / 2).ceil
      @standings_1 = standings[0...half_of_players]
      @standings_2 = standings[half_of_players..-1]
      # make both tables of equal length
      dummy_count = half_of_players - @standings_2.length
      if dummy_count > 0
        @standings_2 += Array.new(dummy_count) { {name: "\u00A0"} }
      end
      render 'final_standings', locals: { title: "Final Standings" }
    else
      ChessResults.parse_rankings_table(@current_links[:ranking][:href]) do |player|
        standings << player
      end
      quarter_of_players = (standings.length.to_f / 4).ceil
      @standings_1 = standings[0...quarter_of_players]
      @standings_2 = standings[quarter_of_players...(quarter_of_players * 2)]
      @standings_3 = standings[(quarter_of_players * 2)...(quarter_of_players * 3)]
      @standings_4 = standings[(quarter_of_players * 3)..-1]
      dummy_count = quarter_of_players - @standings_4.length
      if dummy_count > 0
        @standings_4 += Array.new(dummy_count) { {name: "\u00A0"} }
      end
      render 'standings', locals: { title: "Standings after #{round}" }
    end
  end

  private

  def set_current_links
    @tournament = Tournament.find_by(name: "Rà Suites Canichess FIDE Rated")
    starting_rank_link = ChessResults.ensure_lan_param(@tournament.cr_starting_rank_link)
    @current_links = ChessResults.get_current_round_links(starting_rank_link)
  end

  def enqueue_tpr_job
    if @current_links[:final_ranking]
      standings = @standings_1 + @standings_2
      Rails.logger.info "Enqueueing PlayersTprJob with #{standings.length} standings"
      # start async job to retrieve TPRs
      PlayersTprJob.set(wait: 3.seconds).perform_later(standings)
    end
  end

  def enqueue_pairing_result_job
    if @current_links[:pairing]
      return if @is_completed
      round = @current_links[:pairing][:text]
      current_pairing_link = @current_links[:pairing][:href]
      expires_at = Time.current + 135.minutes 
      Rails.logger.info "Enqueueing PairingResultJob for #{round} with expiration at #{expires_at}"
      PairingResultJob.set(wait: 3.seconds).perform_later(round, current_pairing_link, expires_at)
    end
  end
end
