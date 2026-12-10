package es.safareyes.parking.dto.request;

import es.safareyes.parking.enums.Estado;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public record PlazaRequest(

        @NotNull
        @Positive
        Integer numero,

        @NotNull
        @Min(value = -3, message = "La planta debe estar entre -3 y -1")
        @Max(value = -1, message = "La planta debe estar entre -3 y -1")
        Integer planta,

        @NotBlank
        String tipo,

        @NotNull
        Estado estado

) {}