module Gm
  class RevisionsController < BaseController
    def create
      edition = Edition.find(params[:edition_id])

      if edition.published?
        return redirect_to gm_edition_path(edition), alert: "Published editions can't be revised."
      end

      body = params.dig(:chat_message, :body).to_s.strip
      if body.blank?
        return redirect_to gm_edition_path(edition), alert: "Enter a revision request."
      end

      message = edition.chat_messages.create!(role: "gm", body: body)
      RevisionJob.perform_later(edition.id, message.id)
      redirect_to gm_edition_path(edition)
    end
  end
end
