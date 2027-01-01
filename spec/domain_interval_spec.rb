# frozen_string_literal: true

require_relative "../lib/commandline"
require_relative "../lib/downloader"
require_relative "../lib/novelinfo"
require_relative "../lib/command/setting"

describe DomainInterval do
  let(:setting) { { "download.interval-by-domain" => "syosetu.org=30" } }
  let(:clock) { [1000.0] }
  let(:slept) { [] }

  before do
    described_class.reset
    allow(Inventory).to receive(:load).and_call_original
    allow(Inventory).to receive(:load).with("local_setting").and_return(setting)
    allow(described_class).to receive(:now) { clock[0] }
    allow(described_class).to receive(:sleep) { |s| slept << s; clock[0] += s }
  end

  after { described_class.reset }

  it "同じサイトへのアクセスの間を、経過した時間を引いて指定秒数あける" do
    described_class.wait("https://syosetu.org/novel/1/")
    clock[0] += 12
    described_class.wait("https://syosetu.org/novel/1/1.html")
    clock[0] += 31
    described_class.wait("https://syosetu.org/novel/1/2.html")
    expect(slept).to eq [18.0]
  end

  it "サブドメインは同じサイトとして数え、ほかのサイトは待たない" do
    described_class.wait("https://syosetu.org/novel/1/")
    described_class.wait("https://ncode.syosetu.com/n0000a/")
    described_class.wait("https://notsyosetu.org/")
    expect(slept).to be_empty
    described_class.wait("https://img.syosetu.org/a.png")
    expect(slept).to eq [30.0]
  end

  it "設定がなければ待たない" do
    setting.clear
    2.times { described_class.wait("https://syosetu.org/novel/1/") }
    expect(slept).to be_empty
  end

  it "不正な書式はエラーにする" do
    %w[syosetu.org syosetu.org=abc =4 syosetu.org=-1].each do |v|
      expect { described_class.parse(v) }.to raise_error(ArgumentError)
      expect { Command::Setting.new.casting_variable("download.interval-by-domain", v) }
        .to raise_error(Command::Setting::InvalidSelectValue)
    end
  end
end

describe "続けてアクセスしない" do
  it "目次を渡されたら、古いキャッシュがあっても同じページを取り直さない" do
    url = "https://syosetu.org/novel/1/"
    site = double("setting", multi_match: nil)
    values = { "name" => "spec-hameln", "ncode" => "1", "novel_info_url" => url, "toc_url" => url,
               "novel_type_string" => {}, "story" => "", "length" => "0" }
    allow(site).to receive(:[]) { |k| values[k] }
    expect(URI).not_to receive(:open)
    NovelInfo.load(site, toc_source: "目次")
    NovelInfo.class_variable_get(:@@novel_info_parameters)["spec-hameln"]["1"]["last_load_time"] -= 60
    NovelInfo.load(site, toc_source: "目次")
  end

  it "本文が 403 なら、くり返さずに中断する" do
    downloader = Downloader.allocate
    downloader.instance_variable_set(:@setting, { "encoding" => "UTF-8" })
    downloader.instance_variable_set(:@stream, double("stream", error: nil, puts: nil))
    allow(downloader).to receive(:make_open_uri_options).and_return({})
    allow(downloader).to receive(:sleep)
    expect(URI).to receive(:open).once.and_raise(OpenURI::HTTPError.new("403 Forbidden", nil))
    expect { downloader.download_raw_data("https://example.com/1.html") }.to raise_error(Downloader::SuspendDownload)
  end
end
