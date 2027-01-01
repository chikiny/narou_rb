# frozen_string_literal: true

require "yaml"

# ハーメルンの目次は 2026-12-10 から、1 話おきにリンクの class へ episode-list__link--shaded が付く
describe "webnovel/syosetu.org.yaml の subtitles" do
  let(:pattern) do
    yaml = YAML.safe_load_file(File.expand_path("../webnovel/syosetu.org.yaml", __dir__), aliases: true)
    Regexp.new(yaml["subtitles"], Regexp::MULTILINE)
  end

  def item(index, link_class, before: "")
    <<~HTML
      #{before}<li class="episode-list__item">
        <a href="./#{index}.html" class="#{link_class}">
          <span class="episode-list__mark"></span>
          <span class="episode-list__title">第#{index}話</span>
          <time class="episode-list__date">2026年12月0#{index}日 00:00</time>
        </a>
      </li>
    HTML
  end

  def scan(html)
    html.to_enum(:scan, pattern).map { m = Regexp.last_match; [m[:index], m[:subtitle], m[:chapter]] }
  end

  it "背景色つきの行も、付かない行も、すべての話を読む" do
    chapter = %(<li class="episode-list__chapter"><div class="episode-list__chapter-title">一章</div></li>)
    html = item(1, "episode-list__link episode-list__link--shaded", before: chapter) +
           item(2, "episode-list__link") +
           item(3, "episode-list__link episode-list__link--shaded")
    expect(scan(html)).to eq [["1", "第1話", "一章"], ["2", "第2話", nil], ["3", "第3話", nil]]
  end
end
