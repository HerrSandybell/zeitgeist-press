module Gm
  class EditionsController < BaseController
    def index
      @editions = Edition.includes(:newspaper).order(id: :desc)
    end

    def new
      @spec = EditionSpec.new(year: 500, season: "autumn", day: 1)
      @newspapers = Newspaper.order(:name)
    end

    def create
      @spec = EditionSpec.new(spec_params.to_h.symbolize_keys)

      if @spec.valid?
        edition = Edition.create!(
          newspaper_id: @spec.newspaper_id,
          year: @spec.year, season: @spec.season, day: @spec.day,
          volume: @spec.volume, issue_number: @spec.issue_number,
          attention_bar: @spec.attention_bar.presence,
          generation_status: "pending",
          generation_spec: @spec.to_h.to_json
        )
        EditionGenerationJob.perform_later(edition.id)
        redirect_to gm_edition_path(edition)
      else
        @newspapers = Newspaper.order(:name)
        render :new, status: :unprocessable_entity
      end
    end

    def show
      @edition = Edition.includes(:newspaper, :stories, comments: :character).find(params[:id])
      @lint = lint_for(@edition)
    end

    def publish
      edition = Edition.find(params[:id])
      lint = lint_for(edition)

      if edition.stories.any? && lint&.publishable?
        edition.update!(published: true)
        redirect_to newspaper_edition_path(edition.newspaper, edition), notice: "Edition published."
      else
        redirect_to gm_edition_path(edition), alert: "Blocking violations must be resolved before publishing."
      end
    end

    def retry_generation
      edition = Edition.find(params[:id])

      if edition.generation_status == "failed" && edition.generation_spec.present?
        edition.update!(generation_status: "pending", generation_error: nil)
        EditionGenerationJob.perform_later(edition.id)
      end

      redirect_to gm_edition_path(edition)
    end

    def derived_phase
      phase = CampaignPhase.derive(
        year: params[:year].to_i, season: params[:season].to_s, day: params[:day].to_i
      )
      render json: { phase: phase }
    rescue ArgumentError => e
      render json: { error: e.message }, status: :unprocessable_entity
    end

    private

    def lint_for(edition)
      return nil if edition.stories.empty?

      EditionLinter.new(edition, phase: effective_phase(edition))
    end

    def effective_phase(edition)
      if edition.generation_spec.present?
        EditionSpec.from_h(JSON.parse(edition.generation_spec)).effective_phase
      else
        CampaignPhase.derive(year: edition.year, season: edition.season, day: edition.day)
      end
    end

    def spec_params
      params.require(:edition_spec).permit(
        :newspaper_id, :year, :season, :day, :volume, :issue_number,
        :attention_bar, :phase_override,
        stories: [ :story_type, :prompt ]
      )
    end
  end
end
