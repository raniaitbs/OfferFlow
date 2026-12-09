package main.java.com.offerflow.app;
import java.util.List;

public class Provider {
    private int id;
    private String name;
    private String email;
    private String address;
    private String password;

    public Provider() {
    }

    public Provider(int id, String name, String email, String address, String password) {
        this.id = id;
        this.name = name;
        this.email = email;
        this.address = address;
        this.password = password;
    }

    public int getId() {
        return id;
    }

    public void setId(int id) {
        this.id = id;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getAddress() {
        return address;
    }

    public void setAddress(String address) {
        this.address = address;
    }

    public String getPassword() {
        return password;
    }

    public void setPassword(String password) {
        this.password = password;
    }


    public static Provider signUp(
            List<Provider> providers,
            String name,
            String email,
            String address,
            String password) {
        if (providers == null) {
            throw new IllegalArgumentException("Providers list cannot be null.");
        }
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException("Name is required.");
        }
        if (email == null || email.isBlank() || !email.contains("@")) {
            throw new IllegalArgumentException("A valid email is required.");
        }
        if (address == null || address.isBlank()) {
            throw new IllegalArgumentException("Address is required.");
        }
        if (password == null || password.length() < 6) {
            throw new IllegalArgumentException("Password must be at least 6 characters.");
        }

        for (Provider existing : providers) {
            if (existing.getEmail() != null && existing.getEmail().equalsIgnoreCase(email.trim())) {
                throw new IllegalArgumentException("A provider with this email already exists.");
            }
        }

        int nextId = providers.size() + 1;
        Provider newProvider = new Provider(
                nextId,
                name.trim(),
                email.trim(),
                address.trim(),
                password
        );
        providers.add(newProvider);
        return newProvider;
    }
}