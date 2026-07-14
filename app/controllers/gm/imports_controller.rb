module Gm
  class ImportsController < BaseController
    def new
      @newspapers = Newspaper.order(:name)
    end

    def create
      data = JSON.parse(import_params.fetch(:payload))
      edition_data = data.fetch("edition")

      edition = nil
      Edition.transaction do
        edition = Edition.create!(
          newspaper_id: import_params.fetch(:newspaper_id),
          year: edition_data.fetch("year"),
          season: edition_data.fetch("season"),
          day: edition_data.fetch("day"),
          volume: edition_data.fetch("volume"),
          issue_number: edition_data.fetch("issue_number"),
          generation_status: "ready",
          published: false
        )
        DraftPersister.persist!(edition, {
          "attention_bar" => edition_data["attention_bar"],
          "edition_type" => edition_data["edition_type"],
          "price" => edition_data["price"],
          "city" => edition_data["city"],
          "stories" => edition_data.fetch("stories"),
          "comments" => data.fetch("comments", [])
        })
      end

      redirect_to gm_edition_path(edition), notice: "Imported as a draft — review the lint results below."
    rescue JSON::ParserError, KeyError, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => e
      @newspapers = Newspaper.order(:name)
      flash.now[:alert] = "Import failed: #{e.message}"
      render :new, status: :unprocessable_entity
    end

    private

    def import_params
      params.require(:import).permit(:newspaper_id, :payload)
    end
  end
end
