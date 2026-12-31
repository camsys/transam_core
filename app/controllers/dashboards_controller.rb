class DashboardsController < OrganizationAwareController
 
   add_breadcrumb "Home", :root_path
       
  def index

    @queues = []

    respond_to do |format|
      format.html
    end

  end

end
