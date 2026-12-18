package com.example.krazo;

import jakarta.enterprise.context.RequestScoped;
import jakarta.inject.Inject;
import jakarta.mvc.Controller;
import jakarta.mvc.Models;
import jakarta.mvc.binding.BindingResult;
import jakarta.validation.Valid;
import jakarta.ws.rs.BeanParam;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.core.Response;

@Path("tasks")
@Controller
@RequestScoped
public class TaskController {

    @Inject
    private Models models;

    @Inject
    private BindingResult bindingResult;

    @Inject
    private TaskStore store;

    @Inject
    private FlashMessage flash;

    @GET
    public String list() {
        models.put("tasks", store.all());
        return "tasks.jsp";
    }

    @POST
    public Response create(@Valid @BeanParam TaskForm form) {
        if (bindingResult.isFailed()) {
            models.put("errors", bindingResult.getAllMessages());
            models.put("tasks", store.all());
            return Response.status(Response.Status.BAD_REQUEST).entity("tasks.jsp").build();
        }
        store.add(form.getTitle());
        flash.setText("Added: " + form.getTitle());
        return Response.ok("redirect:/tasks").build();
    }
}
