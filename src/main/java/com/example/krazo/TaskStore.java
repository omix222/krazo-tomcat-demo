package com.example.krazo;

import jakarta.enterprise.context.ApplicationScoped;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

@ApplicationScoped
public class TaskStore {

    private final List<String> titles = new CopyOnWriteArrayList<>();

    public void add(String title) {
        titles.add(title);
    }

    public List<String> all() {
        return List.copyOf(titles);
    }
}
