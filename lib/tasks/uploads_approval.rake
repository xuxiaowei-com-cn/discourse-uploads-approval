# frozen_string_literal: true

namespace :uploads_approval do
  desc "Scan historical uploads and register pending review records"
  task scan_history: :environment do
    result =
      ::DiscourseUploadsApproval::HistoryScanner.start!(
        {},
        started_by: Discourse.system_user,
      )

    if result[:started]
      puts "Started historical upload scan: #{result[:status]["total"]} uploads queued."
    else
      puts "Scan not started (#{result[:reason]}): #{result[:status].to_json}"
    end
  end

  desc "Show upload review statistics and scan status"
  task stats: :environment do
    reviews = ::DiscourseUploadsApproval::Review
    puts "pending=#{reviews.pending.count}"
    puts "approved=#{reviews.approved.count}"
    puts "rejected=#{reviews.rejected.count}"
    puts "exempt=#{reviews.exempt.count}"
    puts "scan=#{::DiscourseUploadsApproval::HistoryScanner.status.to_json}"
  end

  desc "Show the current historical scan status"
  task scan_status: :environment do
    puts ::DiscourseUploadsApproval::HistoryScanner.status.to_json
  end
end
