require 'uri'
require 'nokogiri'
require "faraday"
require "faraday/cookie_jar"
require 'retryable'
require "faraday/follow_redirects"

module ChessResults
  def self.connection
    @connection ||= Faraday.new do |f|
      f.request :url_encoded
      f.response :follow_redirects
      f.response :raise_error
      f.use :cookie_jar
      f.adapter Faraday.default_adapter
    end
  end

  def self.fetch_response(link)
    Retryable.retryable(tries: 4, on: Faraday::Error, sleep: 1) do
      connection.get(link)
    end
  end

  def self.fetch(link)
    fetch_response(link).body
  end

  # String#strip ignores non-breaking spaces (&nbsp;), which chess-results pads cells with.
  def self.clean(node)
    node.text.gsub(/\A[[:space:]]+|[[:space:]]+\z/, '')
  end

  # set language to English
  def self.ensure_lan_param(url)
    uri = URI(url)
    params = URI.decode_www_form(uri.query || "")
    
    # Find and update or add 'lan' param
    lan_index = params.find_index { |key, _| key == 'lan' }
    
    if lan_index
      params[lan_index] = ['lan', '1']  # Update existing
    else
      params << ['lan', '1']  # Add if missing
    end
    
    uri.query = URI.encode_www_form(params)
    uri.to_s
  end

  def self.extract_tpr_from_link(link)
    uri = fetch(link)
    doc = Nokogiri::HTML(uri)
    info = doc.at_css('table.CRs1')

    player = info.css('tr').to_h do |tr|
      k, v = tr.css('td').map { |td| clean(td) }
      [k, v]
    end

    player['Performance rating'].to_i
  end

  def self.get_html_doc link
    response = fetch_response(link)
    doc = Nokogiri::HTML(response.body)
    button = doc.at_css('#cb_alleDetails')

    if button
      puts "button found, submitting form to get tournament details..."

      form = button.ancestors('form').first

      # ASP.NET forms need their hidden state fields (__VIEWSTATE etc.) posted back.
      params = form.css('input[type="hidden"]').to_h { |i| [i['name'], i['value'].to_s] }
      params[button['name']] = button['value']

      final_url = response.env.url.to_s
      action = form['action'].to_s.empty? ? final_url : URI.join(final_url, form['action']).to_s

      response = connection.post(action, params)

      doc = Nokogiri::HTML(response.body)
    end
    doc
  end

  def self.parse_final_ranking(link)
    pp link

    doc = self.get_html_doc(link)

    table = doc.at_css('table.CRs1')

    cols = table.css('tr').first.css('th').map { |th| clean(th) }
    fields = [:no, :sno, :name, :pts]

    name_idx = cols.index('Name')
    sno_idx = cols.index('SNo')
    title_idx = if name_idx - 1 == sno_idx
      nil
    else
      name_idx - 1
    end

    fed_idx = cols.index('FED')
    rtg_idx = cols.index('Rtg')
    pts_idx = cols.index('Pts.')
    tb1_idx = cols.index('TB1')
    tb2_idx = cols.index('TB2')
    tb3_idx = cols.index('TB3')
    tb4_idx = cols.index('TB4')
    tb5_idx = cols.index('TB5')

    players = table.css('tr').drop(1).map do |tr|
      tds = tr.css('td')
      link = tds[name_idx].at_css('a')
      #tpr = extract_tpr_from_link(link['href'])

      yield({
        no:    tds[0].text.to_i,
        sno:   tds[sno_idx].text.to_i,
        title: title_idx ? clean(tds[title_idx]) : nil,
        name:  clean(link),
        fed:   fed_idx ? clean(tds[fed_idx]) : nil,
        player_link:  link['href'],
        #tpr:  tpr,
        rtg:  rtg_idx ? tds[rtg_idx].text.to_i : nil,
        pts:  tds[pts_idx].text.sub(',', '.').to_f,
        tb1:  tds[tb1_idx].text.to_i,
        tb2:  tds[tb2_idx].text.sub(',', '.').to_f,
        tb3:  tds[tb3_idx].text.sub(',', '.').to_f,
        tb4:  tds[tb4_idx].text.sub(',', '.').to_f,
        tb5:  tds[tb5_idx].text.to_i,
      }) if block_given?
    end
  end

  def self.parse_rankings_table link
    uri = fetch(link)
    doc = Nokogiri::HTML(uri)
    table = doc.at_css('table.CRs1')

    cols = table.css('tr').first.css('th, td').map { |cell| clean(cell) }

    fields = [:no, :sno, :name, :pts]

    name_idx = cols.index('Name')
    fed_idx = cols.index('FED')
    sno_idx = cols.index('SNo')
    title_idx = if name_idx - 1 == sno_idx
      nil
    else
      name_idx - 1
    end
    rtg_idx = cols.index('Rtg')
    pts_idx = cols.index('Pts.')

    fields.push(:title) if title_idx
    fields.push(:fed) if fed_idx
    fields.push(:rtg) if rtg_idx
    
    rankings = table.css('tr').drop(1).map do |tr|
      tds = tr.css('td')
      yield({
        no:    tds[0].text.to_i,
        sno:   tds[sno_idx].text.to_i,
        name:  clean(tds[name_idx]),
        title: title_idx ? clean(tds[title_idx]) : nil,
        fed:   fed_idx ? clean(tds[fed_idx]) : nil,
        rtg:   rtg_idx ? tds[rtg_idx].text.to_i : nil,
        pts:   tds[pts_idx].text.sub(',', '.').to_f
      }) if block_given?
    end

    return fields
  end

  def self.parse_pairings_table link
    uri = fetch(link)

    doc = Nokogiri::HTML(uri)
    table = doc.at_css('table.CRs1')

    cols = table.css('tr').first.css('th, td').map { |cell| clean(cell) }
    #pp cols

    # optional cols: Rtg, title, fed
    fields = [:bo, :white, :black, :result, :white_pts, :black_pts]
    board_idx = cols.index('Bo.')
    result_idx = cols.index('Result')
    white_idx = cols.index('White')
    white_pts_idx = cols.index('Pts.')
    black_pts_idx = cols.each_index.select { |i| cols[i] == 'Pts.' }.last
    black_idx = cols.index('Black')

    white_rtg_idx = cols.index('Rtg')
    black_rtg_idx = if white_rtg_idx
      cols.each_index.select { |i| cols[i] == 'Rtg' }.last
    end
    if white_rtg_idx
      fields.push(:white_rtg, :black_rtg)
    end

    # infer fed indexes
    black_fed_idx = if black_idx + 2 >= cols.size
      nil
    else
      black_idx + 2
    end
    white_fed_idx = if black_fed_idx
      board_idx + 1
    end
    if black_fed_idx
      fields.push(:white_fed, :black_fed)
    end

    # infer title indexes
    #pp [board_idx, white_fed_idx, white_idx, white_idx - 1]
    white_title_idx = if [board_idx, white_fed_idx].any?(white_idx - 1)
      nil
    else
      white_idx - 1
    end
    black_title_idx = if white_title_idx
      black_idx - 1
    end
    if white_title_idx
      fields.push(:white_title, :black_title)
    end

    boards = table.css('tr').drop(1).map do |tr|
      tds = tr.css('td')

      yield({
        bo:    tds[board_idx].text.to_i,
        white: {
          name: clean(tds[white_idx]),
          rtg: white_rtg_idx ? tds[white_rtg_idx].text.to_i : nil,
          pts: tds[white_pts_idx].text.to_f,
          title: white_title_idx ? clean(tds[white_title_idx]) : nil,
          fed:  white_fed_idx ? tds[white_fed_idx].at_css('div')&.[]('class').to_s.delete_prefix('tn_') : nil
        },
        black: {
          name: clean(tds[black_idx]),
          rtg: black_rtg_idx ? tds[black_rtg_idx].text.to_i : nil,
          pts: tds[black_pts_idx].text.to_f,
          title: black_title_idx ? clean(tds[black_title_idx]) : nil,
          fed: black_fed_idx ? tds[black_fed_idx].at_css('div')&.[]('class').to_s.delete_prefix('tn_') : nil
        },
        result: clean(tds[result_idx])
      }) if block_given?
    end

    return fields
  end

  def self.row_links(doc, label)
    cell = doc.at_xpath(%(//td[contains(@class,"CRnowrap") and normalize-space(text())="#{label}"]/following-sibling::td[1]))
    return [] unless cell
    clean(cell)
    cell.css('a')
  end

  # link is starting rank page
  def self.get_current_round_links link
    doc = get_html_doc(link)

    # Find the row containing "Board Pairings"
    # Just the round links (skips "not paired"):
    pairings = row_links(doc, "Board Pairings").select { |a| a.text =~ /\ARd\.\d+/ }.map do |link| 
      {
        text: clean(link),
        href: link['href']
      }
    end

    rankings = row_links(doc, "Ranking list after").map do |link|
      {
        text: clean(link),
        href: link['href']
      }
    end

    #pp pairings
    #pp rankings
    is_final_ranking = unless rankings.empty?
      if pairings.last
        total_rounds = pairings.last[:text][/Rd\.\d+\/(\d+)/, 1]
        rankings.last[:text][/Rd\.(\d+)/, 1] == total_rounds
      end
    end

    {
      pairing: pairings.last,
      ranking: rankings.last,
      final_ranking: is_final_ranking
    }
  end
end
