# frozen_string_literal: true

class Admin::NotesController < Admin::BaseController
  before_action :set_notable

  def create
    note = @notable.notes.build(note_params)
    note.author_user = current_user

    if note.save
      redirect_to polymorphic_admin_path(@notable), notice: "Note added successfully"
    else
      redirect_to polymorphic_admin_path(@notable), alert: note.errors.full_messages.join(", ")
    end
  end

  def destroy
    note = @notable.notes.find(params[:id])
    note.destroy!
    redirect_to polymorphic_admin_path(@notable), notice: "Note deleted successfully"
  end

  private

  def set_notable
    @notable = find_notable
  end

  def find_notable
    notable_type = params[:notable_type]
    notable_id = params[:wallet_id] || params[:notable_id]

    case notable_type
    when "Wallet"
      Wallet.find(notable_id)
    else
      raise ActiveRecord::RecordNotFound, "Unknown notable type: #{notable_type}"
    end
  end

  def polymorphic_admin_path(notable)
    case notable
    when Wallet
      admin_wallet_path(notable)
    else
      raise ArgumentError, "Unknown notable type: #{notable.class}"
    end
  end

  def note_params
    params.require(:note).permit(:content)
  end
end
