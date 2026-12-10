package es.safareyes.parking.service.impl;

import es.safareyes.parking.dto.request.TarifaRequest;
import es.safareyes.parking.dto.response.CatalogoTarifasResponse;
import es.safareyes.parking.dto.response.TarifaResponse;
import es.safareyes.parking.exception.RecursoNoEncontradoException;
import es.safareyes.parking.service.TarifaService;
import es.safareyes.parking.mapper.TarifaMapper;
import es.safareyes.parking.entity.Tarifa;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import es.safareyes.parking.repository.ITarifaRepository;

import java.time.LocalDateTime;

@Service
@Transactional(readOnly = true)
public class TarifaServiceImpl implements TarifaService {

    private final ITarifaRepository tarifaRepository;
    private final TarifaMapper tarifaMapper;

    public TarifaServiceImpl(ITarifaRepository tarifaRepository, TarifaMapper tarifaMapper) {
        this.tarifaRepository = tarifaRepository;
        this.tarifaMapper = tarifaMapper;
    }

    @Override
    public TarifaResponse consultarVigente(LocalDateTime fecha) {
        Tarifa tarifa = tarifaRepository.buscarVigente(fecha);
        if (tarifa == null) {
            throw new RecursoNoEncontradoException("No hay una tarifa vigente para esa fecha");
        }
        LocalDateTime manual = tarifa.getFechaActivacionManual();
        LocalDateTime programada = tarifa.getFechaAplicacion();
        if (manual != null && !manual.isAfter(fecha)
                && (programada == null || programada.isAfter(fecha) || manual.isAfter(programada))) {
            return new TarifaResponse(tarifa.getIdTarifa(), tarifa.getPrecioMin(),
                    tarifa.getMinCortesia(), tarifa.getHorasMaximas(), manual);
        }
        return tarifaMapper.toResponse(tarifa);
    }

    @Override
    @PreAuthorize("hasRole('ADMIN')")
    public CatalogoTarifasResponse consultarCatalogo() {
        var tarifas = tarifaRepository.findAllByOrderByIdTarifaDesc().stream()
                .map(tarifaMapper::toResponse)
                .toList();
        Tarifa vigente = tarifaRepository.buscarVigente(LocalDateTime.now());
        return new CatalogoTarifasResponse(tarifas, vigente == null ? null : vigente.getIdTarifa());
    }

    @Override
    @PreAuthorize("hasRole('ADMIN')")
    @Transactional
    public void activar(Integer idTarifa) {
        Tarifa tarifa = tarifaRepository.findById(idTarifa)
                .orElseThrow(() -> new RecursoNoEncontradoException("No se encontró la tarifa"));
        tarifa.setFechaActivacionManual(LocalDateTime.now());
    }

    @Override
    @PreAuthorize("hasRole('ADMIN')")
    @Transactional
    public TarifaResponse crear(TarifaRequest request) {
        return tarifaMapper.toResponse(tarifaRepository.save(tarifaMapper.toEntity(request)));
    }
}
