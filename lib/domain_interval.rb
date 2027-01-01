# frozen_string_literal: true

require "uri"
require_relative "inventory"

#
# サイト（ドメイン）ごとに、アクセスとアクセスの間を指定秒数以上あける
#
# 設定: download.interval-by-domain  例: "syosetu.org=30,ncode.syosetu.com=4"
# 目次・本文・作品情報・挿絵のどの取得でも、直前に wait を呼ぶ。サブドメインも同じ間隔にまとめる
#
module DomainInterval
  @last_access = {}
  @mutex = Mutex.new

  class << self
    # "ドメイン=秒数,..." を { ドメイン => 秒数 } にする。書式が不正なら ArgumentError
    def parse(value)
      value.to_s.split(",").map(&:strip).reject(&:empty?).to_h do |entry|
        domain, seconds = entry.split("=", 2).map(&:strip)
        if domain.to_s.empty? || seconds !~ /\A\d+(\.\d+)?\z/
          raise ArgumentError, "#{entry} は「ドメイン=秒数」の形式で指定して下さい"
        end
        [domain.downcase, seconds.to_f]
      end
    end

    def wait(url)
      intervals = parse(Inventory.load("local_setting")["download.interval-by-domain"])
      return if intervals.empty?
      host = URI.parse(url).host.to_s.downcase
      domain = intervals.keys.find { |d| host == d || host.end_with?(".#{d}") } or return
      # 変換（挿絵）と更新が別スレッドで動いても間隔を守るため、待つ間も他を待たせる
      @mutex.synchronize do
        last = @last_access[domain]
        rest = last ? last + intervals[domain] - now : 0
        sleep(rest) if rest > 0
        @last_access[domain] = now
      end
    end

    def reset
      @last_access.clear
    end

    private

    def now
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
