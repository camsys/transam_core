require 'rails_helper'

# TTPLAT-3132: the ServiceLifeConsumedReport row is deleted by a data migration
# in transam_transit. ReportsController#get_report finds a report by id without
# checking active, so these examples pin what a stale /reports/<id> does once
# its row is gone: Report.find raises RecordNotFound, which Rails maps to 404.
RSpec.describe ReportsController, :type => :controller do

  let(:admin) { create(:admin) }

  let(:missing_report_id) do
    report = create(:report, name: 'Deleted Report', description: 'Deleted Report', class_name: 'NoSuchReport',
                    view_name: 'generic_chart', roles: 'admin', active: true)
    id = report.id
    report.destroy
    id
  end

  before(:each) do
    sign_in admin
  end

  it 'maps RecordNotFound to 404' do
    expect(ActionDispatch::ExceptionWrapper.status_code_for_exception('ActiveRecord::RecordNotFound')).to eq(404)
  end

  it 'GET show of a deleted report raises RecordNotFound' do
    expect(Report.exists?(missing_report_id)).to be false
    expect { get :show, params: {id: missing_report_id} }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it 'GET load of a deleted report raises RecordNotFound' do
    expect(Report.exists?(missing_report_id)).to be false
    expect { get :load, params: {id: missing_report_id}, format: :json }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
