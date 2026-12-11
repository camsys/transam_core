require 'rails_helper'

RSpec.describe TablePreferences do

  # TTPLAT-2728
  # SORT_COLUMN maps each table column key to the SQL that table_sort_string puts in the ORDER BY.
  # A vehicle table missing the entry would not raise; table_sort_string would silently fall back
  # to the table's default sort, so check every vehicle table code explicitly.
  describe 'SORT_COLUMN' do
    it 'maps state_grant_identifier to a sort column on every vehicle table' do
      %i[service_vehicle bus rail_car ferry other_passenger_vehicle].each do |table_code|
        expect(TablePreferences::SORT_COLUMN[table_code][:state_grant_identifier])
          .to eq('state_grant_identifier'), "state_grant_identifier is not mapped on the #{table_code} table"
      end
    end
  end

end
