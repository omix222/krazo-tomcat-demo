package com.example.krazo;

import jakarta.inject.Named;
import jakarta.mvc.RedirectScoped;

import java.io.Serializable;

/** Survives exactly one redirect. */
@Named("flash")
@RedirectScoped
public class FlashMessage implements Serializable {

    private static final long serialVersionUID = 1L;

    private String text;

    public String getText() {
        return text;
    }

    public void setText(String text) {
        this.text = text;
    }
}
