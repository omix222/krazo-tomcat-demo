package com.example.krazo;

import jakarta.mvc.binding.MvcBinding;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import jakarta.ws.rs.FormParam;

public class TaskForm {

    @MvcBinding
    @NotBlank(message = "title is required")
    @Size(max = 20, message = "title must be at most 20 characters")
    @FormParam("title")
    private String title;

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }
}
