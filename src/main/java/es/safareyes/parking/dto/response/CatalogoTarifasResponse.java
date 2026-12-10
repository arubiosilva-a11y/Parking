package es.safareyes.parking.dto.response;

import java.util.List;

public record CatalogoTarifasResponse(List<TarifaResponse> tarifas, Integer idTarifaVigente) {}
