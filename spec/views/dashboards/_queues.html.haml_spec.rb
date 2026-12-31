require 'rails_helper'

# TTPLAT-3132: the tagged assets queue is gone, so these examples use plain
# hashes and a stubbed queue template to keep the unchanged partial covered.
describe "dashboards/_queues.html.haml", :type => :view do
  let(:test_user) { create(:normal_user) }

  before(:each) do
    allow(controller).to receive(:current_user).and_return(test_user)
    assign(:organization_list, Organization.ids)
  end

  it 'renders the My Queues panel with no tabs when there are no queues' do
    assign(:queues, [])
    render

    expect(rendered).to have_content('My Queues')
    expect(rendered).to have_css('ul#queue_tabs')
    expect(rendered).not_to have_css('ul#queue_tabs li')
    expect(rendered).not_to have_css('.tab-pane')
  end

  it 'renders a tab, its count and its body for one queue' do
    stub_template 'dashboards/_test_queue.html.haml' => 'test queue body'
    assign(:queues, [{name: 'Test Queue', view: 'test_queue', objs: []}])
    render

    expect(rendered).to have_link('Test Queue')
    expect(rendered).to have_css('ul#queue_tabs li a span.badge', text: '0')
    expect(rendered).to have_content('test queue body')
  end
end
