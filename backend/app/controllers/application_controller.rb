class ApplicationController < ActionController::API
  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
  rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable_entity
  rescue_from ActionController::ParameterMissing, with: :render_bad_request
  rescue_from ActiveRecord::ReadOnlyRecord, with: :render_forbidden

  private

  def render_not_found(exception)
    render json: { error: { code: "NOT_FOUND", message: exception.message } }, status: :not_found
  end

  def render_unprocessable_entity(exception)
    details = exception.respond_to?(:record) && exception.record ? exception.record.errors.full_messages : []
    render json: { error: { code: "VALIDATION_ERROR", message: exception.message, details: details } }, status: :unprocessable_entity
  end

  def render_bad_request(exception)
    render json: { error: { code: "BAD_REQUEST", message: exception.message } }, status: :bad_request
  end

  def render_forbidden(exception)
    render json: { error: { code: "FORBIDDEN", message: exception.message } }, status: :forbidden
  end

  def paginate(scope)
    page = [ params.fetch(:page, 1).to_i, 1 ].max
    per_page = params.fetch(:per_page, 25).to_i.clamp(1, 200)
    total = scope.count
    records = scope.offset((page - 1) * per_page).limit(per_page)
    [ records, { page: page, per_page: per_page, total: total, total_pages: (total.to_f / per_page).ceil } ]
  end
end
