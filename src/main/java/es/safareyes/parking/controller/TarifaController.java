package es.safareyes.parking.controller;

import es.safareyes.parking.dto.request.TarifaRequest;
import es.safareyes.parking.dto.response.CatalogoTarifasResponse;
import es.safareyes.parking.dto.response.TarifaResponse;
import es.safareyes.parking.service.TarifaService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDateTime;

@RestController
@RequestMapping("/api/v1/tarifas")
@RequiredArgsConstructor
public class TarifaController {

    private final TarifaService service;

    @GetMapping("/vigente")
    public TarifaResponse consultarVigente() {
        return service.consultarVigente(LocalDateTime.now());
    }

    @GetMapping
    public CatalogoTarifasResponse consultarCatalogo() {
        return service.consultarCatalogo();
    }

    @PostMapping("/{id}/activacion")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void activar(@PathVariable Integer id) {
        service.activar(id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public TarifaResponse crear(@Valid @RequestBody TarifaRequest request) {
        return service.crear(request);
    }
}
