require 'rails_helper'

RSpec.describe Task, :type => :model do

  let(:test_task) { create(:task) }

  it 'associations' do
    expect(test_task).to belong_to(:taskable)
    expect(test_task).to belong_to(:user)
    expect(test_task).to belong_to(:organization)
    expect(test_task).to belong_to(:assigned_to_user)
    expect(test_task).to belong_to(:priority_type)
  end

  describe 'validations' do
    it 'must have a user' do
      test_task.user = nil

      expect(test_task.valid?).to be false
    end
    it 'must have a priority type' do
      test_task.priority_type = nil

      expect(test_task.valid?).to be false
    end
    it 'must have an org' do
      test_task.organization = nil

      expect(test_task.valid?).to be false
    end
    it 'must have a subject' do
      test_task.subject = nil

      expect(test_task.valid?).to be false
    end
    it 'must have a body' do
      test_task.body = nil

      expect(test_task.valid?).to be false
    end
    it 'must have a completion date' do
      test_task.complete_by = nil

      expect(test_task.valid?).to be false
    end
  end

  it '#allowable_params' do
    expect(Task.allowable_params).to eq([
      :user_id,
      :organization_id,
      :priority_type_id,
      :assigned_to_user_id,
      :subject,
      :state,
      :body,
      :send_reminder,
      :complete_by
    ])
  end
  it '#active_states' do
    expect(Task.active_states).to eq(["new", "started", "halted"])
  end
  it '#terminal_states' do
    expect(Task.terminal_states).to eq(["cancelled", "completed"])
  end

  it '.name' do
    expect(test_task.name).to eq(test_task.subject)
  end
  it '.set_defaults' do
    expect(test_task.state).to eq('new')
    expect(test_task.send_reminder).to be true
    expect(test_task.complete_by.to_date).to eq(Date.today + 1.week)
  end

  describe '#taskable_path' do
    it 'returns false when there is no taskable' do
      expect(test_task.taskable).to be_nil
      expect(test_task.taskable_path).to be false
    end

    it 'maps an asset taskable to the inventory route' do
      asset = create(:buslike_asset)
      task = create(:task, :taskable => asset)

      path = task.taskable_path
      expect(path).to eq("/inventory/#{asset.object_key}")
      expect(Rails.application.routes.recognize_path(path)).to eq({:controller => 'assets', :action => 'show', :id => asset.object_key})
    end

    describe 'when the configured asset base class is another class' do
      before(:each) do
        allow(Rails.application.config).to receive(:asset_base_class_name).and_return('User')
      end

      it 'maps that class to the inventory route' do
        user = create(:admin)
        task = create(:task, :taskable => user)

        expect(task.taskable_path).to eq("/inventory/#{user.object_key}")
      end

      it 'no longer maps an asset taskable, and returns false' do
        task = create(:task, :taskable => create(:buslike_asset))

        expect(task.taskable_path).to be false
      end
    end

    it 'returns the route of a non-asset taskable whose helper exists' do
      user = create(:admin)
      task = create(:task, :taskable => user)

      expect(task.taskable_path).to eq("/users/#{user.object_key}")
    end

    it 'returns false, without raising, for a taskable whose helper does not exist' do
      # AssetEvent has an object_key but no asset_event_path: its routes are
      # nested under inventory or declared with :only => []
      event = create(:asset_event)
      task = create(:task, :taskable => event)

      expect(Rails.application.routes.url_helpers.respond_to?('asset_event_path')).to be false
      expect { task.taskable_path }.not_to raise_error
      expect(task.taskable_path).to be false
    end

    it 'returns false, without raising, for a taskable with no object_key' do
      # a User, so the helper exists and only the missing object_key is under test
      task = create(:task, :taskable => create(:admin))
      task.taskable.object_key = nil

      expect { task.taskable_path }.not_to raise_error
      expect(task.taskable_path).to be false
    end
  end
end
