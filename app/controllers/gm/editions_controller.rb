module Gm
  class EditionsController < BaseController
    def index
      @editions = Edition.includes(:newspaper).order(id: :desc)
    end

    def new
      @spec = EditionSpec.new(year: 500, season: "autumn", day: 1)
      @newspapers = Newspaper.order(:name)
      @suggestions = suggestion_map
      @prefill_on_connect = true
      @initial_step = 0
    end

    def create
      @spec = EditionSpec.new(spec_params.to_h.symbolize_keys)

      if @spec.valid?
        newspaper = Newspaper.find(@spec.newspaper_id)
        @spec.volume = newspaper.volume_for(@spec.year)
        @spec.issue_number = newspaper.issue_number_for(@spec.year, @spec.season, @spec.day)

        edition = Edition.create!(
          newspaper: newspaper,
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
        @suggestions = suggestion_map
        @prefill_on_connect = false
        @initial_step = initial_step_for(@spec)
        render :new, status: :unprocessable_entity
      end
    end

    def show
      @edition = Edition.includes(:newspaper, :stories, comments: :character).find(params[:id])
      @lint = lint_for(@edition)
      @generation_spec = parse_spec(@edition)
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

    MASTHEAD_ATTRS = %i[newspaper_id year season day volume issue_number attention_bar phase_override].freeze

    # Prefill hints keyed by newspaper id, from each paper's most recent edition:
    # copy its date and volume, suggest the next issue number, and label it so the
    # GM has a reference. Papers with no editions are simply absent.
    def suggestion_map
      Newspaper.includes(:editions).each_with_object({}) do |paper, map|
        latest = paper.editions.max_by(&:id)
        next unless latest

        map[paper.id] = {
          year: latest.year, season: latest.season, day: latest.day,
          label: "Vol. #{latest.volume}, No. #{latest.issue_number} — #{latest.label}",
          published: latest.published
        }
      end
    end

    # Masthead errors send the GM back to step 1; story/composition errors to
    # step 2; masthead wins when both carry errors.
    def initial_step_for(spec)
      return 0 if spec.errors.attribute_names.intersect?(MASTHEAD_ATTRS)

      spec.errors.include?(:stories) ? 1 : 0
    end

    def lint_for(edition)
      return nil if edition.stories.empty?

      EditionLinter.new(edition, phase: edition.effective_phase)
    end

    def parse_spec(edition)
      return nil if edition.generation_spec.blank?

      EditionSpec.from_h(JSON.parse(edition.generation_spec))
    rescue JSON::ParserError
      nil
    end

    def spec_params
      params.require(:edition_spec).permit(
        :newspaper_id, :year, :season, :day,
        :attention_bar, :phase_override,
        stories: [ :story_type, :prompt ]
      )
    end
  end
end
