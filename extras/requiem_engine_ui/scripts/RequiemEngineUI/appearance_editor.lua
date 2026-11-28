-- Presentation adapter only: the generated core owner retains host/lease/camera.
local types=require('openmw.types')
local self=require('openmw.self')
local balance=require('scripts.Requiem.balance_config')
local placement=require('scripts.Requiem.window_placement')
local presentation=require('scripts.Requiem.race_presentation')
local controller=require('scripts.RequiemEngineUI.appearance_controller')
local view=require('scripts.RequiemEngineUI.appearance_view')
local actionHints=require('scripts.Requiem.loadout_action_hints')
local core=require('openmw.core')
local L=core.l10n('RequiemEngineUI')
local R=core.l10n('Requiem')
local ui=require('openmw.ui')
local HINT_LAYER='RequiemChargenActionHints'
local layerRequested=false
local M={}

function M.available()return controller.api()~=nil end

function M.new(opts)
    local model=controller.new(opts.allowed)
    local tabState={tab='appearance',offset=0}
    local editorPlacement=placement.new('chargen.engine.appearance',opts.getElement,opts.allowed)
    local lastRevision=-1
    local hints=actionHints.newMenu(function()return opts.getElement()~=nil and opts.allowed()end,
        {layer=HINT_LAYER})
    local hintWidth,hintHeight,hintRevision,bottomInset
    local function updateHints(screen)
        if ui.layers.indexOf(HINT_LAYER)then layerRequested=false
        elseif not layerRequested then
            ui.layers.insertAfter('RequiemPostChargenEditor',HINT_LAYER,{interactive=true})
            layerRequested=true
        end
        if hintWidth~=screen.x or hintHeight~=screen.y or hintRevision~=model.state.revision or not hints.element()then
            bottomInset=hints.update(screen,{
                {id='appearanceOrbitHint',label=R('ChargenRaceOrbitHint')},
                {id='appearanceZoomHint',label=R('ChargenRaceZoomHint')},
                {id='appearanceContinue',label=L('AppearanceContinue'),key='E',enabled=model.ready()==true,run=model.continue},
            })
            hintWidth,hintHeight,hintRevision=screen.x,screen.y,model.state.revision
        end
        return bottomInset
    end
    local object={}
    function object.geometry(screen)return view.geometry(screen,updateHints(screen))end
    function object.poll()
        model.poll()
        hints.onFrame()
        if lastRevision~=model.state.revision then lastRevision=model.state.revision;return true end
        return false
    end
    function object.ready()return model.ready()end
    function object.finished()return model.finished()end
    function object.finishPlacement()editorPlacement.finish();hints.destroy()end
    function object.onKeyPress(event)return hints.onKeyPress(event)end
    function object.reset()object.finishPlacement();model.reset();tabState={tab='appearance',offset=0}end
    function object.save()return {selection=model.save(),view={tab=tabState.tab,offset=tabState.offset}}end
    function object.load(data)
        object.finishPlacement();model.load(type(data)=='table' and data.selection)
        tabState={tab=type(data)=='table' and data.view and data.view.tab=='traits' and 'traits' or 'appearance',
            offset=type(data)=='table' and data.view and tonumber(data.view.offset)or 0}
    end
    function object.layout(args)
        local record=model.state.actual
        if not record then
            local current=types.NPC.record(self)
            record={race=current.race,isMale=current.isMale==true}
        end
        args.model=model;args.view=tabState;args.editorPlacement=editorPlacement
        args.bottomInset=updateHints(args.screen)
        args.profile=presentation.get(record.race,record.isMale)
        args.baseline=balance.chargen.skills.base
        return view.build(args)
    end
    return object
end

return M
