package com.example.krazo;

import jakarta.inject.Inject;
import jakarta.mvc.Controller;
import jakarta.mvc.Models;
import jakarta.servlet.ServletContext;
import jakarta.ws.rs.DefaultValue;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.Context;

@Path("hello")
public class HelloController {

    @Inject
    private Models models;

    @Context
    private ServletContext servletContext;

    @GET
    @Controller
    public String hello(@QueryParam("name") @DefaultValue("Krazo") String name) {
        models.put("name", name);
        models.put("serverInfo", servletContext.getServerInfo());
        return "hello.jsp";
    }
}
