require 'rails_helper'

# TTPLAT-3132: the handler looks assets up through TransamAsset, not the legacy
# Asset class (whose assets table has been frozen since 2019).
#
# Nothing here reads a real spreadsheet. SpreadsheetReader is stubbed to serve
# one data row, and the event loader is stubbed so the example can see which
# asset reached it. User.find(1) is stubbed because the handler loads the
# system user by that id and the suite does not guarantee that row exists.
#
# Hiding Asset: hide_const alone is not enough in the dummy app. The classic
# autoloader still finds app/models/asset.rb and raises LoadError. Blocking the
# file lookup as well gives the NameError that production raises once asset.rb
# is gone.
RSpec.describe InventoryUpdatesFileHandler do

  # Created before Asset is hidden, so only the handler runs without it.
  let!(:organization) { create(:organization) }
  let!(:other_org)    { create(:organization) }
  let!(:user)         { create(:normal_user, organization: organization) }
  let!(:own_asset)    { create(:buslike_asset, organization: organization) }
  let!(:other_asset)  { create(:buslike_asset, organization: other_org) }

  let(:upload) do
    double('upload', file: double('file', url: 'stubbed.xlsx'), organization: organization,
                     original_filename: 'stubbed.xlsx', user: user)
  end
  let(:handler) { described_class.new(upload) }
  let(:reader)  { double('reader') }
  let(:loader) do
    double('loader', errors?: false, warnings?: false,
                     event: double('event', valid?: false, errors: double('errors', full_messages: [])))
  end

  def hide_legacy_asset
    hide_const('Asset')
    allow(ActiveSupport::Dependencies).to receive(:search_for_file).and_wrap_original do |m, path_suffix|
      path_suffix == 'asset' ? nil : m.call(path_suffix)
    end
  end

  # One data row (row 3, after two header rows) with a service status entry.
  def row_for(asset)
    cells = Array.new(18)
    cells[InventoryUpdatesFileHandler::OBJECT_KEY_COL]    = asset.object_key
    cells[InventoryUpdatesFileHandler::ASSET_SUBTYPE_COL] = asset.asset_subtype.name
    cells[InventoryUpdatesFileHandler::ASSET_TAG_COL]     = asset.asset_tag
    cells[8] = 'In Service'
    cells
  end

  def serve(cells)
    allow(SpreadsheetReader).to receive(:new).and_return(reader)
    allow(reader).to receive_messages(open: nil, num_rows: 3, num_cols: cells.size, last_row: 3,
                                      read: cells, empty_row?: false, close: nil)
    allow(reader).to receive(:empty?) { |first, last| (first..last).all? { |i| cells[i].blank? } }
  end

  def log
    handler.instance_variable_get(:@process_log).to_s
  end

  before do
    allow(User).to receive(:find).and_call_original
    allow(User).to receive(:find).with(1).and_return(user)
    allow(ServiceStatusUpdateEventLoader).to receive(:new).and_return(loader)
  end

  shared_examples 'survivor lookup' do
    it 'finds the survivor asset of the upload organization and hands it to the loader' do
      serve(row_for(own_asset))
      expect(loader).to receive(:process).with(own_asset, anything)

      handler.process(upload)

      expect(log).not_to include('Could not retrieve asset')
    end

    it 'does not find an asset of another organization' do
      serve(row_for(other_asset))
      expect(loader).not_to receive(:process)

      handler.process(upload)

      expect(log).to include("Could not retrieve asset with ID '#{other_asset.object_key}'")
    end
  end

  context 'with Asset present' do
    it_behaves_like 'survivor lookup'
  end

  context 'with Asset hidden' do
    before { hide_legacy_asset }
    it_behaves_like 'survivor lookup'
  end
end
